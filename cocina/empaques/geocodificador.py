"""Adapter de geocodificación sobre Nominatim (OpenStreetMap).

Es el único lugar del backend que habla con un servicio de mapas. Convierte lo
que el cliente escribe («Av. Madero Poniente 123») en coordenadas, y unas
coordenadas en calle y código postal. Lo usan la app (Android y web) mediante
`GET api/direcciones/buscar/` y `GET api/direcciones/inversa/`, así ambas
plataformas se comportan igual.

La búsqueda se limita a una caja alrededor de la cocina (ITM Morelia) para no
devolver una calle homónima de otra ciudad.
"""

import json
from dataclasses import asdict, dataclass
from functools import lru_cache
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from .models import distancia_haversine_km

URL_NOMINATIM = "https://nominatim.openstreetmap.org"
# Nominatim pide identificar a la aplicación con un User-Agent propio.
AGENTE = "CassyFood-proyecto-escolar/1.0"
TIEMPO_ESPERA_S = 8
# ~0.16° ≈ 17 km: cubre el radio de reparto (15 km) alrededor de la cocina.
MARGEN_GRADOS = 0.16
CIUDAD = "Morelia, Michoacán"


class GeocodificadorNoDisponible(Exception):
    """Nominatim no respondió (sin internet, tiempo agotado o error HTTP)."""


@dataclass(frozen=True)
class Lugar:
    calle: str
    codigo_postal: str
    latitud: float
    longitud: float

    def a_dict(self):
        return asdict(self)


def _pedir(ruta, parametros):
    url = f"{URL_NOMINATIM}/{ruta}?{urlencode(parametros)}"
    peticion = Request(url, headers={"User-Agent": AGENTE, "Accept-Language": "es-MX,es"})
    try:
        with urlopen(peticion, timeout=TIEMPO_ESPERA_S) as respuesta:
            return json.loads(respuesta.read().decode("utf-8"))
    except (URLError, TimeoutError, ValueError) as exc:
        raise GeocodificadorNoDisponible(str(exc)) from exc


def _a_lugar(dato):
    direccion = dato.get("address") or {}
    calle = direccion.get("road") or direccion.get("pedestrian") or dato.get("name") or ""
    numero = direccion.get("house_number")
    colonia = (
        direccion.get("neighbourhood")
        or direccion.get("suburb")
        or direccion.get("quarter")
        or direccion.get("town")
        or ""
    )
    partes = [f"{calle} {numero}".strip() if numero else calle, colonia]
    texto = ", ".join(p for p in partes if p)
    return Lugar(
        calle=texto or dato.get("display_name", ""),
        codigo_postal=direccion.get("postcode", ""),
        latitud=round(float(dato["lat"]), 6),
        longitud=round(float(dato["lon"]), 6),
    )


@lru_cache(maxsize=256)
def buscar(texto, latitud_cocina, longitud_cocina):
    """Mejor resultado de la dirección escrita, cerca de la cocina, o None."""
    consulta = texto.strip()
    if "morelia" not in consulta.lower():
        consulta = f"{consulta}, {CIUDAD}"
    caja = ",".join(
        str(v)
        for v in (
            longitud_cocina - MARGEN_GRADOS,
            latitud_cocina + MARGEN_GRADOS,
            longitud_cocina + MARGEN_GRADOS,
            latitud_cocina - MARGEN_GRADOS,
        )
    )
    resultados = _pedir(
        "search",
        {
            "q": consulta,
            "format": "jsonv2",
            "addressdetails": 1,
            "limit": 5,
            "countrycodes": "mx",
            "viewbox": caja,
            "bounded": 1,
        },
    )
    if not resultados:
        return None
    # Una avenida larga regresa varios tramos: se prefiere el que tenga el número
    # exacto y, entre los demás, el más cercano a la cocina.
    def prioridad(dato):
        con_numero = bool((dato.get("address") or {}).get("house_number"))
        distancia = distancia_haversine_km(
            latitud_cocina, longitud_cocina, float(dato["lat"]), float(dato["lon"])
        )
        return (not con_numero, distancia)

    return _a_lugar(min(resultados, key=prioridad))


@lru_cache(maxsize=256)
def inversa(latitud, longitud):
    """Calle y código postal de unas coordenadas, o None."""
    dato = _pedir(
        "reverse",
        {"lat": latitud, "lon": longitud, "format": "jsonv2", "addressdetails": 1, "zoom": 18},
    )
    if not dato or "error" in dato:
        return None
    return _a_lugar(dato)
