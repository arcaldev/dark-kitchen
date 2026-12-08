from django.contrib import admin

from .models import Cocina, ConsultaAsistente, Pedido, Platillo


@admin.register(Platillo)
class PlatilloAdmin(admin.ModelAdmin):
    list_display = ("nombre", "tipo_platillo", "precio_mxn", "temp_servicio_c", "disponible")
    list_filter = ("tipo_platillo", "disponible")
    search_fields = ("nombre", "descripcion")


@admin.register(Pedido)
class PedidoAdmin(admin.ModelAdmin):
    list_display = (
        "folio", "estado", "platillo", "cantidad", "nombre_cliente",
        "distancia_km", "empaque", "corregido_por_reglas", "creado", "enviado_en",
    )
    list_filter = ("estado", "empaque", "corregido_por_reglas")
    search_fields = ("folio", "nombre_cliente")
    readonly_fields = ("folio", "creado")


@admin.register(Cocina)
class CocinaAdmin(admin.ModelAdmin):
    """Solo lectura: la cocina siempre está en el ITM Morelia."""

    list_display = ("nombre", "direccion", "latitud", "longitud")

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(ConsultaAsistente)
class ConsultaAsistenteAdmin(admin.ModelAdmin):
    list_display = ("creado", "mensaje", "intencion", "intencion_modelo", "confianza", "folio")
    list_filter = ("intencion",)
    search_fields = ("mensaje", "respuesta", "folio")
    readonly_fields = (
        "mensaje", "intencion", "intencion_modelo", "confianza", "respuesta", "folio", "creado",
    )
