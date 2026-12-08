"""Rutas del proyecto cocina.

Toda petición entra por aquí (Front Controller de Django) y se reparte a la app
empaques bajo /empaques/.
"""
from django.contrib import admin
from django.urls import include, path
from django.views.generic import RedirectView

urlpatterns = [
    path("", RedirectView.as_view(url="/empaques/", permanent=False)),
    path("admin/", admin.site.urls),
    path("empaques/", include("empaques.urls")),
]
