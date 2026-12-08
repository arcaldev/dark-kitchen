from django.urls import path

from . import views

urlpatterns = [
    path("", views.formulario_recomendar, name="inicio"),
    path("api/platillos/", views.platillos, name="platillos"),
    path("api/platillos/<int:platillo_id>/", views.platillo_detalle, name="platillo_detalle"),
    path("api/empaques/", views.empaques, name="empaques"),
    path("api/cocina/", views.cocina, name="cocina"),
    path("api/direcciones/buscar/", views.buscar_direccion, name="buscar_direccion"),
    path("api/direcciones/inversa/", views.direccion_inversa, name="direccion_inversa"),
    path("api/pedidos/", views.pedidos, name="pedidos"),
    path("api/pedidos/<str:folio>/", views.pedido_por_folio, name="pedido_por_folio"),
    path(
        "api/pedidos/<str:folio>/recomendacion/",
        views.recomendacion_de_pedido,
        name="recomendacion_de_pedido",
    ),
    path("api/pedidos/<str:folio>/enviar/", views.enviar_pedido, name="enviar_pedido"),
    path("api/recomendar/", views.recomendar, name="recomendar"),
    path("api/asistente/", views.asistente, name="asistente"),
]
