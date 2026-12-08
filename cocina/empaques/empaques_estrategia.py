"""Estrategias de empaque (patrón Strategy), equivalente a medios.py del proyecto de clase.

Cada empaque sabe armar su propio plan: indicación para el repartidor, costo,
tiempo máximo de calidad y la VENTANA DE ENTREGA. La vista no sabe nada de
empaques: solo llama crear_empaque(nombre).planear(pedido).
"""

import math
from abc import ABC, abstractmethod

from .reglas import LIMITES, minutos_traslado


def _hhmm(minutos_del_dia):
    """Convierte minutos desde medianoche a "HH:MM" (da la vuelta después de las 24:00)."""
    minutos_del_dia = round(minutos_del_dia) % (24 * 60)
    return f"{minutos_del_dia // 60:02d}:{minutos_del_dia % 60:02d}"


class Empaque(ABC):
    clave = ""
    nombre = ""
    descripcion = ""
    margen_min = 0
    costo_mxn = 0.0
    indicacion = ""

    @abstractmethod
    def planear(self, pedido: dict) -> dict:
        pass

    def _armar_plan(self, pedido, indicacion):
        """Cálculo común: minutos de traslado y ventana de entrega."""
        autonomia = LIMITES[self.clave]["tiempo_calidad_min"]
        minutos = minutos_traslado(pedido)

        hora_listo = pedido["hora_pedido"] * 60 + pedido["tiempo_preparacion_min"]
        inicio = hora_listo + minutos
        fin = inicio + self.margen_min

        advertencia = None
        if fin - hora_listo > autonomia:
            advertencia = (
                f"Si se entrega al final de la ventana pasarán {math.ceil(fin - hora_listo)} min "
                f"desde que sale de cocina y el empaque conserva la calidad {autonomia} min: "
                "conviene entregar al inicio de la ventana."
            )

        return {
            "empaque": self.clave,
            "nombre": self.nombre,
            "distancia_km": pedido["distancia_km"],
            "minutos_traslado": round(minutos),
            "costo_empaque_mxn": self.costo_mxn,
            "indicacion": indicacion,
            "tiempo_max_calidad_min": autonomia,
            "ventana": {
                "hora_listo": _hhmm(hora_listo),
                "inicio": _hhmm(inicio),
                "fin": _hhmm(fin),
                "margen_min": self.margen_min,
                "texto": f"{_hhmm(inicio)} - {_hhmm(fin)}",
            },
            "advertencia": advertencia,
        }


class BolsaKraft(Empaque):
    clave = "bolsa_kraft"
    nombre = "Bolsa kraft"
    descripcion = (
        "Bolsa de papel reciclado para pedidos ligeros y secos a menos de 3 km. "
        "Es la opción más económica, pero casi no conserva la temperatura."
    )
    margen_min = 10
    costo_mxn = 4.0
    indicacion = "doblar la boca de la bolsa dos veces y engrapar el ticket"

    def planear(self, pedido):
        return self._armar_plan(pedido, self.indicacion)


class CajaTermica(Empaque):
    clave = "caja_termica"
    nombre = "Caja térmica"
    descripcion = (
        "Caja aislada que mantiene caliente (o fría) la comida hasta 10 km. "
        "Ideal para pizzas, hamburguesas y alitas."
    )
    margen_min = 15
    costo_mxn = 18.0
    indicacion = "cerrar la tapa de inmediato y no apilar encima de otros pedidos"

    def planear(self, pedido):
        indicacion = self.indicacion
        if pedido["es_crujiente"]:
            indicacion += "; abrir la ventila para que no se acumule vapor"
        return self._armar_plan(pedido, indicacion)


class HermeticoSellado(Empaque):
    clave = "hermetico_sellado"
    nombre = "Hermético sellado"
    descripcion = (
        "Contenedor con tapa a presión y sello que evita derrames hasta 7 km. "
        "Pensado para caldos, ramen, salsas y bebidas."
    )
    margen_min = 20
    costo_mxn = 12.0
    indicacion = "sellar la tapa y transportar en posición vertical"

    def planear(self, pedido):
        return self._armar_plan(pedido, self.indicacion)


class KitDual(Empaque):
    clave = "kit_dual"
    nombre = "Kit dual"
    descripcion = (
        "Empaque con dos compartimentos aislados (hasta 14 km): uno para lo caliente y otro para lo frío. "
        "Así la malteada no se calienta ni la hamburguesa se enfría."
    )
    margen_min = 15
    costo_mxn = 25.0
    indicacion = "acomodar lo caliente y lo frío en compartimentos separados con gel refrigerante"

    def planear(self, pedido):
        frio, caliente = pedido["contiene_frio"], pedido["contiene_caliente"]
        if frio and caliente:
            indicacion = self.indicacion
        elif frio:
            indicacion = "usar los dos compartimentos fríos con gel refrigerante y cerrar bien"
        else:
            # Sin mezcla de temperaturas, los dos compartimentos separan lo
            # líquido de lo crujiente (por ejemplo, el caldo del ramen y las gyozas).
            indicacion = (
                "usar un compartimento para lo líquido (tapa sellada) y otro para lo "
                "crujiente o seco, con la ventila abierta"
            )
        return self._armar_plan(pedido, indicacion)


EMPAQUES = {
    "bolsa_kraft": BolsaKraft,
    "caja_termica": CajaTermica,
    "hermetico_sellado": HermeticoSellado,
    "kit_dual": KitDual,
}


def crear_empaque(nombre: str) -> Empaque:
    return EMPAQUES[nombre]()


def describir_empaques():
    """Ficha de cada empaque: une EMPAQUES (texto, margen, costo) con LIMITES (reglas)."""
    fichas = []
    for clave, clase in EMPAQUES.items():
        fichas.append({
            "empaque": clave,
            "nombre": clase.nombre,
            "descripcion": clase.descripcion,
            "costo_empaque_mxn": clase.costo_mxn,
            "margen_min": clase.margen_min,
            "indicacion": clase.indicacion,
            **LIMITES[clave],
        })
    return fichas
