"""Asistente del comprador (Proyecto 2).

Flujo:  mensaje → intérprete (clasificador .joblib) → intención
        → manejador de esa intención → datos del sistema (repositorio, corpus
          o el flujo del recomendador) → RespuestaAsistente (JSON).

Piezas:
- InterpreteSklearn (Adapter): traduce `predict_proba` del Pipeline de
  scikit-learn a una `Interpretacion` (intención, confianza, alternativas).
- BuscadorCorpus (Adapter): traduce la matriz TF-IDF del corpus a una lista
  de `Fragmento` con documento, título, texto y similitud.
- Asistente: elige el manejador según la intención (Strategy: dict
  MANEJADORES) y arma la respuesta. No toca el ORM: usa el repositorio que le
  pasa la vista.
- obtener_asistente(): carga los .joblib una sola vez (lru_cache).

Lo que el asistente NO hace: decidir el empaque (bolsa kraft, caja térmica,
hermético sellado o kit dual). Eso es del recomendador (recomendador.py +
reglas.py). El asistente explica decisiones ya guardadas en un Pedido o manda
al comprador al flujo donde se calcula (hacer su pedido).
"""
import re
import unicodedata
from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from datetime import datetime
from functools import lru_cache
from pathlib import Path

import joblib
from sklearn.metrics.pairwise import linear_kernel

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"
ARCHIVO_MODELO = CARPETA_MODELOS / "modelo_asistente.joblib"
ARCHIVO_CORPUS = CARPETA_MODELOS / "corpus_asistente.joblib"

# Por debajo de esta probabilidad el asistente no adivina: pide aclaración.
UMBRAL_INTENCION = 0.30
# Similitud mínima (suma de coseno palabras + caracteres, de 0 a 2) para usar
# un fragmento del corpus; si no se alcanza, se dice que no hay ese dato.
UMBRAL_CORPUS = 0.25
# Si el clasificador duda pero el corpus tiene una respuesta muy parecida.
UMBRAL_CORPUS_ALTO = 0.75

# Folio = 8 caracteres hexadecimales con al menos un número (como los que
# genera Pedido con uuid4), para no confundirlo con palabras.
FOLIO = re.compile(r"\b(?=[0-9A-Fa-f]*\d)([0-9A-Fa-f]{8})\b")

# Palabras (sin acentos) con las que el comprador nombra cada tipo de platillo.
TIPOS = {
    "hamburguesas": ("hamburguesa", "hamburguesas", "burger", "burgers"),
    "pizza": ("pizza", "pizzas"),
    "ramen": ("ramen", "caldo", "sopa"),
    "sushi": ("sushi", "roll", "rollo"),
    "tacos": ("taco", "tacos"),
    "ensaladas": ("ensalada", "ensaladas"),
    "postres": ("postre", "postres", "dulce", "malteada", "mochi", "helado"),
    "alitas": ("alita", "alitas"),
}
# Características del platillo que el comprador puede pedir.
CARACTERISTICAS = {
    "frio": ("frio", "fria", "frios", "frias", "fresco", "helado", "bebida"),
    "caliente": ("caliente", "calientes", "calientito"),
    "crujiente": ("crujiente", "crujientes", "frito", "fritos", "dorado", "dorados"),
}
NOMBRE_TIPO = {
    "hamburguesas": "hamburguesas", "pizza": "pizza", "ramen": "ramen", "sushi": "sushi",
    "tacos": "tacos", "ensaladas": "ensaladas", "postres": "postres", "alitas": "alitas",
}
NOMBRE_CARACTERISTICA = {"frio": "fríos", "caliente": "calientes", "crujiente": "crujientes"}
SUGERENCIAS_INICIO = [
    "¿Qué tienen de tacos?",
    "¿Ya viene mi comida?",
    "¿Qué es el kit dual?",
    "¿Hasta dónde reparten?",
]


# ---------------------------------------------------------------------------
# DTOs
# ---------------------------------------------------------------------------

@dataclass(frozen=True)
class Interpretacion:
    intencion: str
    confianza: float
    alternativas: tuple = ()


@dataclass(frozen=True)
class Fragmento:
    documento: str
    titulo: str
    texto: str
    similitud: float


@dataclass
class RespuestaAsistente:
    intencion: str
    respuesta: str
    confianza: float = 0.0
    intencion_modelo: str = ""
    folio: str | None = None
    pedido: dict | None = None
    platillos: list = field(default_factory=list)
    fuentes: list = field(default_factory=list)
    acciones: list = field(default_factory=list)
    sugerencias: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


# ---------------------------------------------------------------------------
# Utilidades de texto
# ---------------------------------------------------------------------------

def normalizar(texto):
    """minúsculas y sin acentos: «Térmica» → «termica»."""
    sin_acentos = unicodedata.normalize("NFKD", texto or "")
    return "".join(c for c in sin_acentos if not unicodedata.combining(c)).lower()


def sacar_folio(texto):
    m = FOLIO.search(texto or "")
    return m.group(1).upper() if m else None


def _contiene(texto_norm, palabras):
    return any(re.search(rf"\b{re.escape(p)}\b", texto_norm) for p in palabras)


def extraer_filtros(texto):
    """Tipos de platillo, características y precio que el comprador mencionó."""
    t = normalizar(texto)
    tipos = [clave for clave, palabras in TIPOS.items() if _contiene(t, palabras)]
    caracteristicas = [clave for clave, palabras in CARACTERISTICAS.items() if _contiene(t, palabras)]
    precio_max = None
    m = re.search(r"(?:menos de|menor a|menores a|hasta|maximo|no mas de|debajo de)\s*\$?\s*(\d{2,5})", t)
    if m:
        precio_max = int(m.group(1))
    orden = None
    if re.search(r"\b(barat\w*|economic\w*|accesible\w*)\b", t):
        orden = "barato"
    elif re.search(r"\b(caro|cara|caros|caras|premium|especial\w*)\b", t):
        orden = "caro"
    return {"tipos": tipos, "caracteristicas": caracteristicas, "precio_max": precio_max, "orden": orden}


NOMBRE_EMPAQUE = {
    "bolsa_kraft": "bolsa kraft",
    "caja_termica": "caja térmica",
    "hermetico_sellado": "hermético sellado",
    "kit_dual": "kit dual",
}


def nombre_empaque(clave):
    return NOMBRE_EMPAQUE.get(clave, clave)


def _pesos(valor):
    return f"${float(valor):,.0f}"


def _fecha(iso):
    try:
        f = datetime.fromisoformat(iso)
    except (TypeError, ValueError):
        return None
    meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
    return f"{f.day} {meses[f.month - 1]} a las {f:%H:%M}"


def _confianza_visible(recomendacion):
    """Confianza del empaque recomendado repartida entre los empaques que el
    pedido puede usar (la misma que muestra la app)."""
    clave = recomendacion.get("empaque_recomendado") or recomendacion.get("empaque")
    fuera = {d.get("empaque") for d in recomendacion.get("descartados") or []}
    visibles = [
        item for item in recomendacion.get("ranking") or []
        if item.get("empaque") not in fuera or item.get("empaque") == clave
    ]
    total = sum(item.get("confianza") or 0 for item in visibles)
    propia = next((item.get("confianza") or 0 for item in visibles if item.get("empaque") == clave), None)
    if not total or propia is None:
        return recomendacion.get("confianza") or 0
    return propia / total


def _resumen_pedido(pedido):
    """Versión compacta del Pedido para la tarjeta del chat."""
    recomendacion = pedido.get("recomendacion") or {}
    plan = recomendacion.get("plan") or {}
    ventana = plan.get("ventana") or {}
    platillo = pedido.get("platillo") or {}
    return {
        "folio": pedido["folio"],
        "estado": pedido["estado"],
        "empaque": recomendacion.get("empaque") or None,
        "platillo": platillo.get("nombre"),
        "cantidad": pedido.get("cantidad", 1),
        "minutos": plan.get("minutos_traslado"),
        "distancia_km": pedido.get("distancia_km"),
        "llega_entre": ventana.get("texto"),
        "destino": pedido.get("direccion_envio") or None,
        "corregido_por_reglas": recomendacion.get("corregido_por_reglas", False),
    }


# ---------------------------------------------------------------------------
# Adapters de los artefactos entrenados
# ---------------------------------------------------------------------------

class InterpreteIntenciones(ABC):
    @abstractmethod
    def interpretar(self, texto: str) -> Interpretacion:
        pass


class InterpreteSklearn(InterpreteIntenciones):
    """Adapter: Pipeline de scikit-learn (predict_proba, classes_) → Interpretacion."""

    def __init__(self, ruta=ARCHIVO_MODELO):
        if not Path(ruta).exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Ejecute dataset-darkkitchen/asistente/entrenar_asistente.py."
            )
        self._modelo = joblib.load(ruta)

    def interpretar(self, texto):
        probabilidades = self._modelo.predict_proba([texto])[0]
        ranking = sorted(
            zip(self._modelo.classes_, probabilidades), key=lambda par: -par[1]
        )
        return Interpretacion(
            intencion=str(ranking[0][0]),
            confianza=round(float(ranking[0][1]), 3),
            alternativas=tuple(
                {"intencion": str(i), "confianza": round(float(p), 3)} for i, p in ranking[1:3]
            ),
        )


class BuscadorCorpus:
    """Adapter: índice TF-IDF del corpus (.joblib) → lista de Fragmento."""

    def __init__(self, ruta=ARCHIVO_CORPUS):
        if not Path(ruta).exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Ejecute dataset-darkkitchen/asistente/entrenar_asistente.py."
            )
        indice = joblib.load(ruta)
        self._vectorizador = indice["vectorizador"]
        self._matriz = indice["matriz"]
        self._fragmentos = indice["fragmentos"]

    def buscar(self, texto, k=2, documentos=None):
        similitudes = linear_kernel(self._vectorizador.transform([texto]), self._matriz).ravel()
        orden = similitudes.argsort()[::-1]
        resultado = []
        for i in orden:
            f = self._fragmentos[i]
            if documentos and f["documento"] not in documentos:
                continue
            resultado.append(Fragmento(f["documento"], f["titulo"], f["texto"], round(float(similitudes[i]), 3)))
            if len(resultado) == k:
                break
        return resultado


# ---------------------------------------------------------------------------
# Asistente
# ---------------------------------------------------------------------------

class Asistente:
    def __init__(self, interprete: InterpreteIntenciones, buscador: BuscadorCorpus):
        self.interprete = interprete
        self.buscador = buscador

    def responder(self, texto, repositorio, folio_contexto=None):
        texto = (texto or "").strip()
        interpretacion = self.interprete.interpretar(texto)
        intencion = interpretacion.intencion
        folio = sacar_folio(texto)

        # Ajustes deterministas sobre la salida del modelo (documentados):
        # 1) un folio escrito es un dato fuerte: el comprador quiere su pedido;
        if folio and intencion in ("saludo", "agradecimiento", "fuera_dominio", "buscar_producto"):
            intencion = "rastreo_folio"
        # 2) si el modelo duda y el corpus tiene una respuesta muy parecida,
        #    se responde con el corpus;
        elif intencion in ("fuera_dominio",) or interpretacion.confianza < UMBRAL_INTENCION:
            mejores = self.buscador.buscar(texto, k=1)
            if mejores and mejores[0].similitud >= UMBRAL_CORPUS_ALTO:
                intencion = "informacion"
            elif interpretacion.confianza < UMBRAL_INTENCION:
                # 3) si no, no adivina.
                intencion = "no_entendido"

        # El folio de la conversación sirve para «¿y por qué salió en kit dual?».
        if folio is None and intencion in ("rastreo_folio", "pregunta_empaque"):
            folio = folio_contexto

        manejador = self.MANEJADORES.get(intencion, Asistente._fuera_dominio)
        respuesta = manejador(self, texto, folio, repositorio)
        respuesta.intencion = intencion
        respuesta.intencion_modelo = interpretacion.intencion
        respuesta.confianza = interpretacion.confianza
        return respuesta

    # ---- manejadores (uno por intención) ---------------------------------

    def _saludo(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="saludo",
            respuesta=(
                "¡Hola! Aquí CassyFood. Dime tu folio y te cuento en qué va tu comida, "
                "te explico por qué viajó en bolsa kraft, caja térmica, hermético "
                "sellado o kit dual, te recomiendo algo del menú o te resuelvo dudas "
                "de horarios y zona de reparto."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _agradecimiento(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="agradecimiento",
            respuesta="¡A ti! Que la disfrutes. Si se te antoja algo más, aquí sigo.",
            sugerencias=["¿Qué me recomiendas hoy?", "Buscar otro folio"],
        )

    def _rastreo_folio(self, texto, folio, repositorio):
        if not folio:
            return RespuestaAsistente(
                intencion="rastreo_folio",
                respuesta=(
                    "Pásame tu folio y lo busco. Lo encuentras en la confirmación de "
                    "tu compra: 8 caracteres entre números y letras (A a F), como A1A244D1."
                ),
                acciones=[{"tipo": "abrir_pedidos", "etiqueta": "Abrir Pedidos"}],
            )
        pedido = repositorio.pedido_por_folio(folio)
        if pedido is None:
            return RespuestaAsistente(
                intencion="rastreo_folio",
                folio=folio,
                respuesta=(
                    f"No encontré ningún pedido con el folio {folio}. Compáralo con el "
                    "de tu confirmación o búscalo en la pestaña Pedidos."
                ),
            )
        r = _resumen_pedido(pedido)
        partes = [f"Tu folio {folio}"]
        if r["platillo"]:
            partes.append(f" ({r['cantidad']} × {r['platillo']})")
        fecha = _fecha(pedido.get("creado"))
        partes.append(f" entró a la cocina{f' el {fecha}' if fecha else ''}.")
        if r["estado"] == "pendiente":
            partes.append(
                " Sigue pendiente: aún está en preparación. En cuanto salga sabrás "
                "en qué empaque va y a qué hora llega."
            )
        else:
            partes.append(f" Ya va en camino en {nombre_empaque(r['empaque'])}")
            if r["minutos"] is not None:
                partes.append(f"; el trayecto toma unos {r['minutos']} min")
            if r["distancia_km"] is not None:
                partes.append(f" ({float(r['distancia_km']):.1f} km)")
            partes.append(".")
            if r["llega_entre"]:
                partes.append(f" Espéralo entre las {r['llega_entre'].replace(' - ', ' y las ')}.")
        if r["destino"]:
            partes.append(f" Se entrega en {r['destino']}.")
        return RespuestaAsistente(
            intencion="rastreo_folio",
            folio=folio,
            pedido=r,
            respuesta="".join(partes),
            fuentes=[{"documento": "pedido", "titulo": f"Registro del folio {folio}"}],
            acciones=[{"tipo": "ver_folio", "etiqueta": "Ver mi pedido", "folio": folio}],
            sugerencias=["¿Por qué va en ese empaque?"] if r["estado"] == "enviado" else [],
        )

    def _pregunta_empaque(self, texto, folio, repositorio):
        pedido = repositorio.pedido_por_folio(folio) if folio else None
        if pedido is None:
            fragmento = self._mejor_fragmento(
                texto, documentos=("tipos_de_empaque", "reglas_de_empaque", "como_funciona_recomendador")
            )
            explicacion = fragmento.texto if fragmento else (
                "Usamos cuatro empaques: bolsa kraft, caja térmica, hermético sellado y "
                "kit dual. Cuál toca depende del platillo y de la distancia."
            )
            pedido_txt = (
                f" Eso sí, el folio {folio} no aparece en el sistema." if folio else
                " Con tu folio te digo exactamente por qué el tuyo va como va."
            )
            return RespuestaAsistente(
                intencion="pregunta_empaque",
                folio=folio,
                respuesta=explicacion + pedido_txt,
                fuentes=[_fuente(fragmento)] if fragmento else [],
            )

        recomendacion = pedido.get("recomendacion")
        if not recomendacion:
            return RespuestaAsistente(
                intencion="pregunta_empaque",
                folio=folio,
                pedido=_resumen_pedido(pedido),
                respuesta=(
                    f"El folio {folio} sigue pendiente, así que todavía no tiene empaque. "
                    "Se le asigna al salir de cocina según tu platillo y qué tan lejos "
                    "vives; vuelve a preguntarme en un rato."
                ),
                fuentes=[{"documento": "pedido", "titulo": f"Registro del folio {folio}"}],
                acciones=[{"tipo": "ver_folio", "etiqueta": "Ver mi pedido", "folio": folio}],
            )

        empaque = nombre_empaque(recomendacion["empaque"])
        recomendado = nombre_empaque(recomendacion.get("empaque_recomendado") or recomendacion["empaque"])
        # Al comprador solo se le cuenta la elección del modelo con su confianza;
        # el filtro interno de empaques no se menciona.
        explicacion = (
            f"Tu folio {folio} va en {recomendado}. El modelo lo escogió con "
            f"{_confianza_visible(recomendacion):.0%} de seguridad, viendo tu "
            "platillo y la distancia hasta tu casa."
        )
        if empaque != recomendado:
            explicacion += f" Al final la cocina lo mandó en {empaque}."
        plan = recomendacion.get("plan") or {}
        if plan.get("indicacion"):
            costo = plan.get("costo_empaque_mxn", 0)
            explicacion += (
                f" Instrucción para el repartidor: {plan['indicacion']}"
                f"{f' (el empaque cuesta {_pesos(costo)})' if costo else ''}."
            )
        return RespuestaAsistente(
            intencion="pregunta_empaque",
            folio=folio,
            pedido=_resumen_pedido(pedido),
            respuesta=explicacion,
            fuentes=[{"documento": "pedido", "titulo": f"Decisión guardada del folio {folio}"}],
            acciones=[{"tipo": "ver_folio", "etiqueta": "Ver mi pedido", "folio": folio}],
        )

    def _recomendar_empaque(self, texto, folio, repositorio):
        filtros = extraer_filtros(texto)
        platillos = []
        if filtros["tipos"] or filtros["caracteristicas"]:
            platillos = repositorio.buscar_platillos(
                tipos=filtros["tipos"], caracteristicas=filtros["caracteristicas"], limite=3
            )
        respuesta = (
            "Eso lo resuelve el recomendador de la cocina: un modelo elige el "
            "empaque viendo tu platillo y la distancia. Pide lo que se te antoje y, "
            "cuando salga, pregúntame con tu folio cómo viaja."
        )
        fuentes = []
        dato = self._mejor_fragmento(texto, documentos=("reglas_de_empaque",), minimo=0.45)
        if dato:
            respuesta += f" Te sirve saber: «{dato.texto}»"
            fuentes.append(_fuente(dato))
        acciones = [
            {"tipo": "pedir_platillo", "etiqueta": f"Pedir {p['nombre']}", "platillo_id": p["id"]}
            for p in platillos
        ]
        acciones.append({"tipo": "ver_catalogo", "etiqueta": "Ver el menú"})
        return RespuestaAsistente(
            intencion="recomendar_empaque",
            respuesta=respuesta,
            platillos=platillos,
            fuentes=fuentes,
            acciones=acciones,
        )

    def _buscar_producto(self, texto, folio, repositorio):
        filtros = extraer_filtros(texto)
        platillos = repositorio.buscar_platillos(
            tipos=filtros["tipos"],
            caracteristicas=filtros["caracteristicas"],
            precio_max=filtros["precio_max"],
            orden=filtros["orden"],
            limite=4,
        )
        descripcion = _describir_filtros(filtros)
        if platillos:
            lista = ", ".join(f"{p['nombre']} ({_pesos(p['precio_mxn'])})" for p in platillos)
            respuesta = f"Del menú{descripcion} tengo {'esta opción' if len(platillos) == 1 else 'estas opciones'}: {lista}."
        else:
            platillos = repositorio.platillos_destacados(limite=4)
            respuesta = (
                f"Ahorita no hay nada{descripcion} en el menú, pero estos son de "
                "los que más salen:"
            )
        return RespuestaAsistente(
            intencion="buscar_producto",
            respuesta=respuesta,
            platillos=platillos,
            fuentes=[{"documento": "catalogo", "titulo": "Catálogo de platillos"}],
        )

    def _informacion(self, texto, folio, repositorio):
        fragmentos = self.buscador.buscar(texto, k=2)
        utiles = [f for f in fragmentos if f.similitud >= UMBRAL_CORPUS]
        if not utiles:
            return RespuestaAsistente(
                intencion="informacion",
                respuesta=(
                    "Eso no viene en lo que sé de CassyFood y no quiero darte un dato "
                    "falso. Sí te puedo ayudar con empaques, horarios de entrega, zona "
                    "de reparto, cómo pedir o el estado de tu folio."
                ),
                sugerencias=SUGERENCIAS_INICIO[1:],
            )
        usados = [utiles[0]]
        # Un segundo fragmento solo si es casi tan relevante como el primero.
        if len(utiles) > 1 and utiles[1].similitud >= utiles[0].similitud * 0.85:
            usados.append(utiles[1])
        return RespuestaAsistente(
            intencion="informacion",
            respuesta=" ".join(f.texto for f in usados),
            fuentes=[_fuente(f) for f in usados],
        )

    def _fuera_dominio(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="fuera_dominio",
            respuesta=(
                "Ahí no te puedo ayudar; lo mío es la comida de CassyFood: tus "
                "pedidos, el menú, las entregas y los empaques."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _no_entendido(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="no_entendido",
            respuesta=(
                "Creo que no te entendí bien. ¿Buscas tu pedido, algo del menú, o "
                "tienes una duda de empaques, horarios o zona de reparto?"
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _mejor_fragmento(self, texto, documentos=None, minimo=UMBRAL_CORPUS):
        fragmentos = self.buscador.buscar(texto, k=1, documentos=documentos)
        if fragmentos and fragmentos[0].similitud >= minimo:
            return fragmentos[0]
        return None

    MANEJADORES = {
        "saludo": _saludo,
        "agradecimiento": _agradecimiento,
        "rastreo_folio": _rastreo_folio,
        "pregunta_empaque": _pregunta_empaque,
        "recomendar_empaque": _recomendar_empaque,
        "buscar_producto": _buscar_producto,
        "informacion": _informacion,
        "fuera_dominio": _fuera_dominio,
        "no_entendido": _no_entendido,
    }


def _fuente(fragmento):
    return {"documento": fragmento.documento, "titulo": fragmento.titulo}


def _describir_filtros(filtros):
    partes = []
    if filtros["tipos"]:
        partes.append(" de " + " o ".join(NOMBRE_TIPO[t] for t in filtros["tipos"]))
    if filtros["caracteristicas"]:
        partes.append(" " + " y ".join(NOMBRE_CARACTERISTICA[c] for c in filtros["caracteristicas"]))
    if filtros["precio_max"]:
        partes.append(f" de hasta {_pesos(filtros['precio_max'])}")
    if filtros["orden"] == "barato":
        partes.append(", del más económico al más caro")
    elif filtros["orden"] == "caro":
        partes.append(", de los más especiales")
    return "".join(partes)


@lru_cache(maxsize=1)
def obtener_asistente() -> Asistente:
    """Carga los dos .joblib una sola vez por proceso."""
    return Asistente(InterpreteSklearn(), BuscadorCorpus())
