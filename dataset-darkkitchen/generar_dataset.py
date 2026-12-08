"""Genera un dataset sintético de pedidos de una dark kitchen con el empaque recomendado.

Cada fila es un pedido por enviar. La logística se resume en una sola variable:
la distancia en km de la cocina al cliente. Las características del platillo se
generan de forma coherente con su tipo (el ramen lleva caldo, el sushi va frío, la
pizza va caliente y crujiente...). La etiqueta (tipo_empaque) se calcula con
reglas parecidas a las del negocio, pero NO idénticas a reglas.py, y después se
le agrega ruido: así el modelo a veces se equivoca y las reglas lo corrigen.

Uso:
    python generar_dataset.py
    python generar_dataset.py --filas 5000 --semilla 7 --salida pedidos.csv
"""

import argparse

import numpy as np
import pandas as pd

EMPAQUES = ("bolsa_kraft", "caja_termica", "hermetico_sellado", "kit_dual")

TIPOS_PLATILLO = (
    "hamburguesas", "pizza", "ramen", "sushi", "tacos", "ensaladas", "postres", "alitas",
)

# Perfil de cada tipo de platillo:
# (es_caliente, temp_min, temp_max, liquido_min, liquido_max,
#  prob_crujiente, prep_min, prep_max, peso_min, peso_max)  ← peso por platillo
PERFILES = {
    "hamburguesas": (True, 60, 75, 0, 5, 0.80, 10, 20, 0.35, 0.60),
    "pizza": (True, 65, 80, 0, 3, 0.90, 12, 25, 0.50, 1.00),
    "ramen": (True, 70, 85, 50, 80, 0.05, 10, 20, 0.60, 0.90),
    "sushi": (False, 4, 10, 0, 8, 0.20, 15, 30, 0.30, 0.50),
    "tacos": (True, 55, 70, 8, 20, 0.20, 8, 15, 0.25, 0.45),
    "ensaladas": (False, 4, 10, 2, 12, 0.10, 5, 12, 0.30, 0.50),
    "postres": (False, 2, 8, 0, 15, 0.05, 5, 10, 0.15, 0.40),
    "alitas": (True, 60, 75, 0, 8, 0.85, 15, 25, 0.40, 0.80),
}

# Probabilidad de que el pedido mezcle frío y caliente
# (por ejemplo, hamburguesa + malteada o ramen + mochi helado).
PROB_MIXTO = 0.18

# Las distancias de reparto se reparten entre 0.3 y 14 km (la mayoría, cortas).
DISTANCIA_MIN_KM = 0.3
DISTANCIA_MAX_KM = 14

# A partir de esta distancia la comida caliente necesita caja térmica (etiqueta).
KM_CALIENTE_LEJOS = 4

COLUMNAS = [
    "id_pedido",
    "distancia_km",
    "num_platillos",
    "peso_kg",
    "temp_servicio_c",
    "porcentaje_liquido",
    "contiene_frio",
    "contiene_caliente",
    "es_crujiente",
    "hora_pedido",
    "tiempo_preparacion_min",
    "tipo_platillo",
    "tipo_empaque",
]


def generar_pedido(rng):
    tipo = rng.choice(TIPOS_PLATILLO)
    (caliente, t_min, t_max, l_min, l_max,
     p_cruj, prep_min, prep_max, peso_min, peso_max) = PERFILES[tipo]

    num_platillos = int(rng.integers(1, 6))
    peso = sum(rng.uniform(peso_min, peso_max) for _ in range(num_platillos))
    temp = rng.uniform(t_min, t_max)
    liquido = rng.uniform(l_min, l_max)
    crujiente = int(rng.random() < p_cruj)
    prep = int(rng.integers(prep_min, prep_max + 1))

    contiene_caliente = int(caliente)
    contiene_frio = int(not caliente)

    # Algunos pedidos agregan un acompañante de la temperatura contraria.
    if rng.random() < PROB_MIXTO:
        contiene_caliente = contiene_frio = 1
        num_platillos += 1
        if caliente:
            # Malteada, refresco o helado: agrega peso y algo de líquido.
            peso += rng.uniform(0.3, 0.6)
            liquido = min(100, liquido + rng.uniform(0, 15))
        else:
            # Un platillo caliente acompaña al frío; la temperatura más extrema
            # pasa a ser la caliente.
            peso += rng.uniform(0.3, 0.7)
            temp = rng.uniform(60, 80)

    # Distribución triangular: abundan los pedidos cercanos y hay pocos lejanos.
    distancia = rng.triangular(DISTANCIA_MIN_KM, 2.5, DISTANCIA_MAX_KM)

    return {
        "distancia_km": round(distancia, 2),
        "num_platillos": num_platillos,
        "peso_kg": round(peso, 2),
        "temp_servicio_c": round(float(np.clip(temp, 2, 85)), 1),
        "porcentaje_liquido": round(float(np.clip(liquido, 0, 100)), 1),
        "contiene_frio": contiene_frio,
        "contiene_caliente": contiene_caliente,
        "es_crujiente": crujiente,
        "hora_pedido": int(rng.integers(8, 24)),
        "tiempo_preparacion_min": prep,
        "tipo_platillo": tipo,
    }


def etiquetar(rng, pedido):
    """Etiqueta parecida a las reglas del negocio, pero no idéntica a reglas.py."""
    if pedido["contiene_frio"] and pedido["contiene_caliente"]:
        return "kit_dual" if rng.random() < 0.8 else "caja_termica"
    if pedido["porcentaje_liquido"] > 25:
        if rng.random() < 0.85:
            return "hermetico_sellado"
    if pedido["contiene_caliente"] and pedido["distancia_km"] > KM_CALIENTE_LEJOS:
        return "caja_termica"
    return "bolsa_kraft"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--filas", type=int, default=3000)
    parser.add_argument("--semilla", type=int, default=42)
    parser.add_argument("--ruido", type=float, default=0.10)
    parser.add_argument("--salida", default="pedidos_comida.csv")
    args = parser.parse_args()

    rng = np.random.default_rng(args.semilla)

    filas = []
    for i in range(args.filas):
        pedido = generar_pedido(rng)
        pedido["tipo_empaque"] = etiquetar(rng, pedido)
        pedido["id_pedido"] = f"P{i + 1:05d}"
        filas.append(pedido)

    # Ruido: el 10 % de las etiquetas cambia a otro empaque al azar
    # (errores de captura, decisiones distintas de cada cocinero...).
    cambiar = rng.choice(args.filas, size=int(args.filas * args.ruido), replace=False)
    for indice in cambiar:
        actual = filas[indice]["tipo_empaque"]
        otros = [e for e in EMPAQUES if e != actual]
        filas[indice]["tipo_empaque"] = rng.choice(otros)

    datos = pd.DataFrame(filas, columns=COLUMNAS)
    datos.to_csv(args.salida, index=False)

    print(f"Pedidos generados: {len(datos)} en {args.salida}\n")
    conteo = datos["tipo_empaque"].value_counts()
    proporcion = datos["tipo_empaque"].value_counts(normalize=True)
    print(pd.DataFrame({"pedidos": conteo, "proporcion": proporcion.round(3)}))

    minimo = proporcion.min()
    if minimo < 0.10:
        print(f"\nAVISO: una clase tiene solo {minimo:.1%}; ajusten las proporciones.")
    else:
        print("\nLas 4 clases tienen al menos el 10 % de los pedidos.")


if __name__ == "__main__":
    main()
