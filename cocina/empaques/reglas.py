# Límites que ningún modelo puede saltarse. El modelo aprende de ejemplos y
# a veces se equivoca; estas reglas vienen de la cocina y no se negocian.
# Además de lo físicamente posible (peso, líquido, distancia), protegen la
# CALIDAD de la comida: no mezclar frío con caliente, no humedecer lo
# crujiente, no derramar caldos.
#
# distancia_max_km: hasta dónde el empaque conserva la temperatura.
# tiempo_calidad_min: minutos que la comida se mantiene bien desde que sale de cocina.
LIMITES = {
    "bolsa_kraft": {"distancia_max_km": 3, "tiempo_calidad_min": 18, "peso_kg": 3, "liquido_max": 5},
    "caja_termica": {"distancia_max_km": 10, "tiempo_calidad_min": 40, "peso_kg": 8, "liquido_max": 20},
    "hermetico_sellado": {"distancia_max_km": 7, "tiempo_calidad_min": 40, "peso_kg": 6, "liquido_max": 100},
    "kit_dual": {"distancia_max_km": 14, "tiempo_calidad_min": 55, "peso_kg": 12, "liquido_max": 100},
}

# Más allá de esta distancia la cocina no reparte.
DISTANCIA_MAX_REPARTO_KM = 15

# Lo crujiente aguanta poco encerrado en un hermético: a partir de aquí se humedece.
KM_MAX_CRUJIENTE_HERMETICO = 5

# Velocidad promedio de reparto en ciudad. Solo convierte km en minutos para la
# ventana de entrega; el modelo y las reglas trabajan en km.
VELOCIDAD_REPARTO_KMH = 20


def minutos_traslado(pedido):
    """Minutos de la cocina al cliente a la velocidad promedio de reparto."""
    return pedido["distancia_km"] / VELOCIDAD_REPARTO_KMH * 60


def razon_imposible(empaque, pedido):
    """Regresa None si el empaque sirve, o el texto del motivo si no."""
    limite = LIMITES[empaque]
    distancia = pedido["distancia_km"]
    frio = bool(pedido["contiene_frio"])
    caliente = bool(pedido["contiene_caliente"])

    if (frio or caliente) and distancia > limite["distancia_max_km"]:
        return (
            f"el cliente está a {distancia:g} km y el empaque conserva la temperatura "
            f"hasta {limite['distancia_max_km']} km"
        )
    if pedido["peso_kg"] > limite["peso_kg"]:
        return f"el pedido pesa {pedido['peso_kg']:g} kg y el empaque aguanta {limite['peso_kg']} kg"
    if pedido["porcentaje_liquido"] > limite["liquido_max"]:
        return (
            f"lleva {pedido['porcentaje_liquido']:g} % de líquido y el empaque "
            f"admite {limite['liquido_max']} %"
        )
    if frio and caliente and empaque != "kit_dual":
        return "mezcla frío y caliente: solo el kit dual los separa"
    if (
        pedido["es_crujiente"]
        and distancia > KM_MAX_CRUJIENTE_HERMETICO
        and empaque == "hermetico_sellado"
    ):
        return (
            f"es crujiente y va a más de {KM_MAX_CRUJIENTE_HERMETICO} km: "
            "el vapor encerrado lo humedece"
        )
    return None


def es_posible(empaque, pedido):
    return razon_imposible(empaque, pedido) is None
