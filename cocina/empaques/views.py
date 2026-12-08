import json
import logging
from decimal import Decimal

from django.http import JsonResponse
from django.shortcuts import render
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_http_methods, require_POST

from . import geocodificador
from .asistente import FOLIO, obtener_asistente
from .empaques_estrategia import EMPAQUES, crear_empaque, describir_empaques
from .models import Cocina, ConsultaAsistente, Pedido, Platillo
from .reglas import DISTANCIA_MAX_REPARTO_KM, razon_imposible
from .repositorio import RepositorioCocina
from .recomendador import (
    CAMPOS,
    CAMPOS_NUMERICOS,
    MODELOS,
    modelos_disponibles,
    obtener_recomendador,
)

# Rangos válidos de cada campo numérico (mínimo, máximo).
RANGOS = {
    "distancia_km": (0.1, DISTANCIA_MAX_REPARTO_KM),
    "num_platillos": (1, 20),
    "peso_kg": (0.05, 30),
    "temp_servicio_c": (2, 85),
    "porcentaje_liquido": (0, 100),
    "contiene_frio": (0, 1),
    "contiene_caliente": (0, 1),
    "es_crujiente": (0, 1),
    "hora_pedido": (8, 23),
    "tiempo_preparacion_min": (5, 40),
}
registro = logging.getLogger(__name__)

CAMPOS_BINARIOS = ["contiene_frio", "contiene_caliente", "es_crujiente"]
CAMPOS_ENTEROS = ["num_platillos", "hora_pedido", "tiempo_preparacion_min"] + CAMPOS_BINARIOS

CATEGORIAS = {
    "tipo_platillo": [clave for clave, _ in Platillo.TIPOS],
}


def responder(datos, status=200):
    return JsonResponse(
        datos, status=status, safe=False, json_dumps_params={"ensure_ascii": False}
    )


def error(mensaje, status=400, **extra):
    return responder({"error": mensaje, **extra}, status=status)


def leer_json(request):
    """Regresa (cuerpo, None) o (None, respuesta_de_error)."""
    try:
        cuerpo = json.loads(request.body)
    except (json.JSONDecodeError, UnicodeDecodeError):
        return None, error("el cuerpo debe ser JSON")
    if not isinstance(cuerpo, dict):
        return None, error("el cuerpo debe ser un objeto JSON")
    return cuerpo, None


def leer_coordenadas(cuerpo):
    """Regresa ((latitud, longitud), None) o (None, respuesta_de_error)."""
    try:
        latitud = float(cuerpo["latitud"])
        longitud = float(cuerpo["longitud"])
    except (KeyError, TypeError, ValueError):
        return None, error("latitud y longitud deben ser números")
    if not (-90 <= latitud <= 90 and -180 <= longitud <= 180):
        return None, error("coordenadas fuera de rango")
    return (latitud, longitud), None


# ---------------------------------------------------------------- HTML


def formulario_recomendar(request):
    """Página HTML para probar el modelo desde el navegador."""
    return render(
        request,
        "empaques/recomendar.html",
        {"modelos": modelos_disponibles(), "categorias": CATEGORIAS},
    )


# ---------------------------------------------------------------- Catálogo y cocina


@require_GET
def platillos(request):
    consulta = Platillo.objects.all()
    texto = request.GET.get("q", "").strip()
    if texto:
        consulta = consulta.filter(nombre__icontains=texto)
    return responder({"platillos": [p.a_dict() for p in consulta]})


@require_GET
def platillo_detalle(request, platillo_id):
    platillo = Platillo.objects.filter(pk=platillo_id).first()
    if platillo is None:
        return error("platillo no encontrado", status=404)
    return responder(platillo.a_dict())


@require_GET
def empaques(request):
    return responder({"empaques": describir_empaques()})


@require_GET
def cocina(request):
    """Ubicación de la cocina (fija en el ITM Morelia): de ahí se miden todas las distancias."""
    return responder(Cocina.actual().a_dict())


# ---------------------------------------------------------------- Direcciones


@require_GET
def buscar_direccion(request):
    """Convierte la dirección que escribe el cliente en coordenadas (cerca de la cocina)."""
    texto = request.GET.get("q", "").strip()
    if len(texto) < 4:
        return error("escribe la calle y el número")
    cocina_actual = Cocina.actual()
    try:
        lugar = geocodificador.buscar(texto, cocina_actual.latitud, cocina_actual.longitud)
    except geocodificador.GeocodificadorNoDisponible:
        return error("no se pudo consultar el mapa; intenta de nuevo", status=503)
    if lugar is None:
        return error("no encontramos esa dirección en Morelia", status=404)
    distancia = cocina_actual.distancia_a_km(lugar.latitud, lugar.longitud)
    return responder({**lugar.a_dict(), "distancia_km": round(distancia, 2)})


@require_GET
def direccion_inversa(request):
    """Calle y código postal del punto que el cliente dejó bajo el pin del mapa."""
    try:
        latitud = round(float(request.GET["lat"]), 5)
        longitud = round(float(request.GET["lng"]), 5)
    except (KeyError, ValueError):
        return error("lat y lng deben ser números")
    try:
        lugar = geocodificador.inversa(latitud, longitud)
    except geocodificador.GeocodificadorNoDisponible:
        return error("no se pudo consultar el mapa; intenta de nuevo", status=503)
    if lugar is None:
        return error("no hay una calle en ese punto", status=404)
    return responder(lugar.a_dict())


# ---------------------------------------------------------------- Pedidos


@csrf_exempt
@require_http_methods(["GET", "POST"])
def pedidos(request):
    if request.method == "GET":
        consulta = Pedido.objects.exclude(estado=Pedido.SIMULACION).select_related("platillo")
        return responder({"pedidos": [p.a_dict() for p in consulta]})
    return crear_pedido(request)


def crear_pedido(request):
    cuerpo, falla = leer_json(request)
    if falla:
        return falla

    faltantes = [
        campo
        for campo in (
            "platillo_id", "cantidad", "nombre_cliente", "direccion_envio", "latitud", "longitud",
        )
        if campo not in cuerpo
    ]
    if faltantes:
        return error("faltan campos", campos=faltantes)

    try:
        platillo_id = int(cuerpo["platillo_id"])
        cantidad = int(cuerpo["cantidad"])
    except (TypeError, ValueError):
        return error("platillo_id y cantidad deben ser números enteros")
    if cantidad < 1:
        return error("la cantidad debe ser al menos 1")

    nombre = str(cuerpo["nombre_cliente"] or "").strip()
    direccion = str(cuerpo["direccion_envio"] or "").strip()
    if not nombre:
        return error("el nombre del cliente no puede estar vacío")
    if not direccion:
        return error("la dirección de envío no puede estar vacía")

    coordenadas, falla = leer_coordenadas(cuerpo)
    if falla:
        return falla

    platillo = Platillo.objects.filter(pk=platillo_id).first()
    if platillo is None:
        return error("el platillo no existe")
    if not platillo.disponible:
        return error("el platillo no está disponible")

    # La distancia la calcula el servidor desde la cocina: el cliente no la teclea.
    distancia = round(Cocina.actual().distancia_a_km(*coordenadas), 2)
    if distancia > DISTANCIA_MAX_REPARTO_KM:
        return error(
            f"la dirección está a {distancia:g} km de la cocina; "
            f"solo repartimos hasta {DISTANCIA_MAX_REPARTO_KM} km",
            distancia_km=distancia,
        )

    pedido = Pedido.objects.create(
        platillo=platillo,
        cantidad=cantidad,
        nombre_cliente=nombre,
        direccion_envio=direccion,
        interior=str(cuerpo.get("interior") or "").strip()[:60],
        codigo_postal=str(cuerpo.get("codigo_postal") or "").strip()[:10],
        latitud=coordenadas[0],
        longitud=coordenadas[1],
        distancia_km=max(distancia, 0.1),
        total_mxn=platillo.precio_mxn * Decimal(cantidad),
    )
    return responder(pedido.a_dict(), status=201)


@require_GET
def pedido_por_folio(request, folio):
    pedido = Pedido.objects.select_related("platillo").filter(folio=folio.upper()).first()
    if pedido is None:
        return error(f"no existe un pedido con folio {folio}", status=404)
    return responder(pedido.a_dict())


# ---------------------------------------------------------------- Recomendador


def validar_entradas(cuerpo):
    """Revisa los 11 campos. Regresa (entradas, None) o (None, respuesta_de_error)."""
    faltantes = [campo for campo in CAMPOS if campo not in cuerpo]
    if faltantes:
        return None, error("faltan campos", campos=faltantes)

    entradas = {}
    for campo in CAMPOS_NUMERICOS:
        try:
            valor = float(cuerpo[campo])
        except (TypeError, ValueError):
            return None, error(f"el campo {campo} debe ser un número")
        minimo, maximo = RANGOS[campo]
        if not minimo <= valor <= maximo:
            return None, error(f"el campo {campo} debe estar entre {minimo} y {maximo}")
        if campo in CAMPOS_ENTEROS:
            if valor != int(valor):
                return None, error(f"el campo {campo} debe ser entero")
            valor = int(valor)
        entradas[campo] = valor

    for campo, opciones in CATEGORIAS.items():
        valor = str(cuerpo[campo]).strip().lower()
        if valor not in opciones:
            return None, error(f"valor no válido para {campo}", opciones=opciones)
        entradas[campo] = valor

    return entradas, None


def ejecutar_recomendador(entradas, modelo_id="arbol"):
    """Modelo + reglas. Regresa (resultado, None) o (None, respuesta_de_error)."""
    try:
        return obtener_recomendador(modelo_id).explicar(entradas), None
    except FileNotFoundError as falla_modelo:
        return None, error(str(falla_modelo), status=503)


def campos_guardados(entradas, resultado, empaque):
    """Campos del Pedido con el resultado del recomendador y el empaque final."""
    return {
        "entradas": entradas,
        "empaque": empaque,
        "empaque_recomendado": resultado.empaque,
        "preferido_por_modelo": resultado.preferido_por_modelo,
        "confianza": resultado.confianza,
        "corregido_por_reglas": resultado.corregido_por_reglas,
        "motivo": resultado.motivo,
        "ranking": resultado.ranking,
        "descartados": resultado.descartados,
        "plan": crear_empaque(empaque).planear(entradas),
    }


@csrf_exempt
@require_POST
def recomendar(request):
    """Simulación del administrador: calcula y guarda como «simulacion».

    Los pedidos de clientes no pasan por aquí: primero se consulta
    GET pedidos/<folio>/recomendacion/ y luego se envía con POST pedidos/<folio>/enviar/.
    """
    cuerpo, falla = leer_json(request)
    if falla:
        return falla

    modelo_id = cuerpo.pop("modelo", "arbol") or "arbol"
    if modelo_id not in MODELOS:
        return error("modelo desconocido", modelos=list(MODELOS.keys()))
    if cuerpo.get("folio"):
        return error(
            "para un pedido usa GET pedidos/<folio>/recomendacion/ y POST pedidos/<folio>/enviar/"
        )

    entradas, falla = validar_entradas(cuerpo)
    if falla:
        return falla
    resultado, falla = ejecutar_recomendador(entradas, modelo_id)
    if falla:
        return falla

    campos = campos_guardados(entradas, resultado, resultado.empaque)
    pedido = Pedido.objects.create(
        estado=Pedido.SIMULACION, distancia_km=entradas["distancia_km"], **campos
    )
    return responder(respuesta_recomendacion(resultado, pedido), status=201)


def respuesta_recomendacion(resultado, pedido):
    """JSON de la recomendación con el empaque final y el plan guardados en el pedido."""
    respuesta = resultado.a_dict()
    respuesta["empaque"] = pedido.empaque
    respuesta["motivo"] = pedido.motivo
    respuesta["empaque_recomendado"] = resultado.empaque
    respuesta["plan"] = pedido.plan
    respuesta["folio"] = pedido.folio
    respuesta["estado"] = pedido.estado
    respuesta["enviado_en"] = pedido.enviado_en.isoformat() if pedido.enviado_en else None
    return respuesta


# ---------------------------------------------------------------- Envío de pedidos


def entradas_de_pedido(pedido):
    """Los 11 campos del modelo armados con lo que el cliente pidió: platillo,
    cantidad, hora en que se hizo el pedido y distancia calculada al crearlo."""
    platillo = pedido.platillo
    hora = timezone.localtime(pedido.creado).hour if pedido.creado else timezone.localtime().hour
    return {
        "distancia_km": min(max(pedido.distancia_km or 0.1, 0.1), DISTANCIA_MAX_REPARTO_KM),
        "num_platillos": min(max(pedido.cantidad, 1), 20),
        "peso_kg": round(min(max(platillo.peso_kg * pedido.cantidad, 0.05), 30), 2),
        "temp_servicio_c": platillo.temp_servicio_c,
        "porcentaje_liquido": platillo.porcentaje_liquido,
        "contiene_frio": int(platillo.es_frio),
        "contiene_caliente": int(not platillo.es_frio),
        "es_crujiente": int(platillo.es_crujiente),
        "hora_pedido": min(max(hora, 8), 23),
        "tiempo_preparacion_min": min(max(platillo.tiempo_preparacion_min, 5), 40),
        "tipo_platillo": platillo.tipo_platillo,
    }


def pedido_pendiente(folio):
    """Regresa (pedido, None) o (None, respuesta_de_error)."""
    pedido = Pedido.objects.select_related("platillo").filter(folio=folio.upper()).first()
    if pedido is None:
        return None, error(f"no existe un pedido con folio {folio}", status=404)
    if pedido.estado != Pedido.PENDIENTE:
        return None, error(
            f"el pedido {pedido.folio} ya está en estado «{pedido.estado}»; "
            "solo se envían pedidos pendientes",
            status=409,
            estado=pedido.estado,
        )
    if pedido.platillo is None:
        return None, error(f"el pedido {pedido.folio} no tiene platillo", status=400)
    return pedido, None


def opciones_de_empaque(entradas, resultado):
    """Los 4 empaques en el orden del ranking: confianza, si las reglas lo
    permiten (y por qué no) y el plan que tendría el envío con cada uno."""
    opciones = []
    for item in resultado.ranking:
        empaque = item["empaque"]
        razon = razon_imposible(empaque, entradas)
        opciones.append({
            "empaque": empaque,
            "confianza": item["confianza"],
            "recomendado": empaque == resultado.empaque,
            "posible": razon is None,
            "razon": razon,
            "plan": crear_empaque(empaque).planear(entradas) if razon is None else None,
        })
    return opciones


@require_GET
def recomendacion_de_pedido(request, folio):
    """Vista previa: recomienda con los datos del pedido SIN enviarlo ni guardar nada."""
    pedido, falla = pedido_pendiente(folio)
    if falla:
        return falla
    entradas = entradas_de_pedido(pedido)
    resultado, falla = ejecutar_recomendador(entradas)
    if falla:
        return falla

    respuesta = resultado.a_dict()
    respuesta["empaque_recomendado"] = resultado.empaque
    respuesta["plan"] = crear_empaque(resultado.empaque).planear(entradas)
    respuesta["folio"] = pedido.folio
    respuesta["estado"] = pedido.estado
    respuesta["entradas"] = entradas
    respuesta["opciones"] = opciones_de_empaque(entradas, resultado)
    return responder(respuesta)


@csrf_exempt
@require_POST
def enviar_pedido(request, folio):
    """Envía el pedido con el empaque que eligió el administrador (por defecto,
    el recomendado). Las reglas siguen mandando: un empaque imposible se rechaza."""
    cuerpo, falla = leer_json(request)
    if falla:
        return falla
    pedido, falla = pedido_pendiente(folio)
    if falla:
        return falla

    entradas = entradas_de_pedido(pedido)
    resultado, falla = ejecutar_recomendador(entradas)
    if falla:
        return falla

    empaque = str(cuerpo.get("empaque") or resultado.empaque).strip()
    if empaque not in EMPAQUES:
        return error("empaque desconocido", opciones=list(EMPAQUES.keys()))
    razon = razon_imposible(empaque, entradas)
    if razon is not None:
        return error(f"no se puede enviar en {empaque}: {razon}", empaque=empaque)

    campos = campos_guardados(entradas, resultado, empaque)
    if empaque != resultado.empaque:
        campos["motivo"] += f"; el administrador eligió {empaque} en lugar de {resultado.empaque}"

    # Asignar empaque y enviar en una sola operación. El filtro por estado
    # evita que dos administradores envíen el mismo pedido al mismo tiempo.
    actualizados = Pedido.objects.filter(pk=pedido.pk, estado=Pedido.PENDIENTE).update(
        estado=Pedido.ENVIADO, enviado_en=timezone.now(), **campos
    )
    if actualizados == 0:
        return error(f"el pedido {pedido.folio} ya fue enviado", status=409, estado=Pedido.ENVIADO)
    pedido.refresh_from_db()
    return responder(respuesta_recomendacion(resultado, pedido))


# ---------------------------------------------------------------- Asistente (Proyecto 2)


MAX_CARACTERES_ASISTENTE = 500


@csrf_exempt
@require_POST
def asistente(request):
    """Chat del comprador: {"mensaje": "...", "folio_contexto": "A1A244D1"?}.

    La vista es delgada: valida, pide al asistente (que carga sus .joblib una
    vez), guarda la consulta en la bitácora y responde JSON. No entrena nada
    ni decide empaques.
    """
    cuerpo, falla = leer_json(request)
    if falla:
        return falla

    mensaje = cuerpo.get("mensaje", cuerpo.get("texto", ""))
    if not isinstance(mensaje, str) or not mensaje.strip():
        return error("escribe un mensaje para el asistente")
    if len(mensaje) > MAX_CARACTERES_ASISTENTE:
        return error(f"el mensaje no puede pasar de {MAX_CARACTERES_ASISTENTE} caracteres")

    # Folio de la conversación (para preguntas de seguimiento sin folio).
    folio_contexto = cuerpo.get("folio_contexto")
    if not (isinstance(folio_contexto, str) and FOLIO.fullmatch(folio_contexto.strip())):
        folio_contexto = None
    else:
        folio_contexto = folio_contexto.strip().upper()

    try:
        bot = obtener_asistente()
    except FileNotFoundError as falta:
        return error(str(falta), status=503)

    resultado = bot.responder(mensaje, RepositorioCocina(), folio_contexto=folio_contexto)

    ConsultaAsistente.objects.create(
        mensaje=mensaje.strip(),
        intencion=resultado.intencion,
        intencion_modelo=resultado.intencion_modelo,
        confianza=resultado.confianza,
        respuesta=resultado.respuesta,
        folio=resultado.folio or "",
    )
    return responder(resultado.a_dict())
