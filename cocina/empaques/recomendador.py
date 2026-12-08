from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from functools import lru_cache
from pathlib import Path

import joblib
import pandas as pd

from .reglas import razon_imposible

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"

MODELOS = {
    "arbol": {
        "archivo": "modelo_empaque.joblib",
        "nombre": "Árbol de decisión",
        "etiqueta_motivo": "árbol de decisión",
    },
}

CAMPOS_NUMERICOS = [
    "distancia_km", "num_platillos", "peso_kg", "temp_servicio_c",
    "porcentaje_liquido", "contiene_frio", "contiene_caliente", "es_crujiente",
    "hora_pedido", "tiempo_preparacion_min",
]
CAMPOS_TEXTO = ["tipo_platillo"]
CAMPOS = CAMPOS_NUMERICOS + CAMPOS_TEXTO

# Empaque de respaldo si las reglas descartan todo: el kit dual es el más
# completo (más autonomía, más peso, separa frío y caliente).
EMPAQUE_RESPALDO = "kit_dual"


@dataclass(frozen=True)
class Sugerencia:
    empaque: str
    motivo: str


@dataclass
class ResultadoRecomendacion:
    empaque: str
    motivo: str
    modelo: str
    modelo_nombre: str
    preferido_por_modelo: str
    confianza: float
    corregido_por_reglas: bool
    ranking: list
    descartados: list
    proceso: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


class RecomendadorIA(ABC):
    @abstractmethod
    def sugerir(self, pedido: dict) -> Sugerencia:
        pass

    @abstractmethod
    def explicar(self, pedido: dict) -> ResultadoRecomendacion:
        pass


class RecomendadorSklearn(RecomendadorIA):
    """Cualquier Pipeline de scikit-learn con predict_proba → Sugerencia + proceso."""

    def __init__(self, clave: str):
        if clave not in MODELOS:
            raise ValueError(f"modelo desconocido: {clave}")
        info = MODELOS[clave]
        ruta = CARPETA_MODELOS / info["archivo"]
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Entrene el modelo y cópielo a empaques/modelo/."
            )
        self.clave = clave
        self.nombre = info["nombre"]
        self.etiqueta_motivo = info["etiqueta_motivo"]
        self._modelo = joblib.load(ruta)

    def sugerir(self, pedido):
        resultado = self.explicar(pedido)
        return Sugerencia(resultado.empaque, resultado.motivo)

    def explicar(self, pedido):
        proceso = [
            {
                "paso": 1,
                "titulo": "Pedido recibido",
                "detalle": "La vista valida los 11 campos del pedido y se los pasa al adaptador.",
            },
            {
                "paso": 2,
                "titulo": f"El modelo ({self.nombre}) calcula probabilidades",
                "detalle": (
                    "predict_proba responde un porcentaje por cada empaque. "
                    "Todavía no se elige nada definitivo."
                ),
            },
        ]

        datos = pd.DataFrame([pedido], columns=CAMPOS)
        probabilidades = self._modelo.predict_proba(datos)[0]
        ranking = sorted(
            [
                {"empaque": empaque, "confianza": round(float(p), 3)}
                for empaque, p in zip(self._modelo.classes_, probabilidades)
            ],
            key=lambda item: -item["confianza"],
        )
        preferido = ranking[0]["empaque"]

        proceso.append({
            "paso": 3,
            "titulo": "Ranking del modelo",
            "detalle": (
                f"Prefiere {preferido} "
                f"({ranking[0]['confianza']:.0%}). "
                "Los demás quedan como alternativas."
            ),
            "ranking": ranking,
        })

        descartados = []
        elegido = None
        confianza_elegida = 0.0
        for item in ranking:
            empaque = item["empaque"]
            razon = razon_imposible(empaque, pedido)
            if razon is None:
                elegido = empaque
                confianza_elegida = item["confianza"]
                break
            descartados.append({
                "empaque": empaque,
                "confianza": item["confianza"],
                "razon": razon,
            })

        proceso.append({
            "paso": 4,
            "titulo": "Las reglas filtran lo imposible",
            "detalle": (
                "Se recorre el ranking de más a menos probable y se descarta "
                "cualquier empaque que rompa límites de distancia, peso, "
                "líquido, mezcla frío/caliente o crujiente."
            ),
            "descartados": descartados,
        })

        if elegido is None:
            elegido = EMPAQUE_RESPALDO
            confianza_elegida = next(
                item["confianza"] for item in ranking if item["empaque"] == elegido
            )
            motivo = "ningún empaque sugerido era posible; se usa el kit dual de respaldo"
            corregido = True
        else:
            motivo = f"{self.etiqueta_motivo}, confianza {confianza_elegida:.0%}"
            corregido = elegido != preferido
            if corregido:
                motivo += (
                    f"; se descartó {preferido} porque "
                    f"{descartados[0]['razon']}"
                )

        proceso.append({
            "paso": 5,
            "titulo": "Empaque sugerido",
            "detalle": motivo,
            "empaque": elegido,
            "corregido_por_reglas": corregido,
        })

        proceso.append({
            "paso": 6,
            "titulo": "La estrategia del empaque arma el plan",
            "detalle": (
                f'crear_empaque("{elegido}").planear(pedido) calcula minutos de '
                "traslado (a partir de los km), costo, indicación y la ventana de "
                "entrega. La vista "
                "solo ensambla la respuesta JSON."
            ),
        })

        return ResultadoRecomendacion(
            empaque=elegido,
            motivo=motivo,
            modelo=self.clave,
            modelo_nombre=self.nombre,
            preferido_por_modelo=preferido,
            confianza=confianza_elegida,
            corregido_por_reglas=corregido,
            ranking=ranking,
            descartados=descartados,
            proceso=proceso,
        )


def modelos_disponibles():
    disponibles = []
    for clave, info in MODELOS.items():
        ruta = CARPETA_MODELOS / info["archivo"]
        disponibles.append({
            "id": clave,
            "nombre": info["nombre"],
            "archivo": info["archivo"],
            "listo": ruta.exists(),
        })
    return disponibles


@lru_cache(maxsize=8)
def obtener_recomendador(clave: str = "arbol") -> RecomendadorIA:
    return RecomendadorSklearn(clave or "arbol")
