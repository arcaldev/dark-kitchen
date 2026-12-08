"""Repository: el asistente consulta datos vivos solo por aquí.

`asistente.py` no importa modelos de Django ni escribe consultas del ORM; recibe
un objeto con estos métodos. Así el asistente se puede probar con un
repositorio falso y la base de datos puede cambiar sin tocar el bot.
"""
from django.db.models import Q

from .models import Pedido, Platillo


class RepositorioCocina:
    """Acceso de solo lectura a pedidos y catálogo para el asistente."""

    def pedido_por_folio(self, folio):
        # Las simulaciones de la cocina no son pedidos de clientes: no se rastrean.
        pedido = (
            Pedido.objects.select_related("platillo")
            .filter(folio=(folio or "").upper())
            .exclude(estado=Pedido.SIMULACION)
            .first()
        )
        return pedido.a_dict() if pedido else None

    def buscar_platillos(
        self, tipos=(), caracteristicas=(), precio_max=None, orden=None, limite=4,
    ):
        """Platillos disponibles del catálogo que coinciden con los filtros."""
        consulta = Platillo.objects.filter(disponible=True)
        if tipos:
            consulta = consulta.filter(tipo_platillo__in=list(tipos))
        if "frio" in caracteristicas and "caliente" not in caracteristicas:
            consulta = consulta.filter(temp_servicio_c__lt=20)
        if "caliente" in caracteristicas and "frio" not in caracteristicas:
            consulta = consulta.filter(temp_servicio_c__gte=20)
        if "crujiente" in caracteristicas:
            consulta = consulta.filter(Q(es_crujiente=True))
        if precio_max is not None:
            consulta = consulta.filter(precio_mxn__lte=precio_max)
        if orden == "barato":
            consulta = consulta.order_by("precio_mxn")
        elif orden == "caro":
            consulta = consulta.order_by("-precio_mxn")
        return [p.a_dict() for p in consulta[:limite]]

    def platillos_destacados(self, limite=4):
        return [p.a_dict() for p in Platillo.objects.filter(disponible=True).order_by("precio_mxn")[:limite]]
