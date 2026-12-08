import json
from unittest import mock

from django.test import TestCase

from . import geocodificador
from .empaques_estrategia import BolsaKraft, CajaTermica, crear_empaque, describir_empaques
from .models import Cocina, Pedido, Platillo, distancia_haversine_km
from .reglas import LIMITES, es_posible, minutos_traslado, razon_imposible

# La cocina está fija en el ITM Morelia (19.72176, -101.18532).
# 1° de latitud ≈ 111.2 km: sumar 0.0719° equivale a ~8 km al norte.
LAT_COCINA, LNG_COCINA = 19.72176, -101.18532
LAT_8KM = LAT_COCINA + 0.0719
LAT_20KM = LAT_COCINA + 0.18


def pedido_base(**cambios):
    """Pedido caliente, ligero, seco y cercano: cualquier empaque sirve."""
    pedido = {
        "distancia_km": 1.0,
        "num_platillos": 1,
        "peso_kg": 1.0,
        "temp_servicio_c": 70,
        "porcentaje_liquido": 0,
        "contiene_frio": 0,
        "contiene_caliente": 1,
        "es_crujiente": 0,
        "hora_pedido": 13,
        "tiempo_preparacion_min": 15,
        "tipo_platillo": "hamburguesas",
    }
    pedido.update(cambios)
    return pedido


# Sushi a 8 km: el modelo prefiere bolsa kraft (99 %), pero la bolsa conserva la
# temperatura solo hasta 3 km → las reglas lo corrigen.
PEDIDO_CORREGIDO = pedido_base(
    distancia_km=8, num_platillos=2, peso_kg=0.7, temp_servicio_c=6,
    porcentaje_liquido=3, contiene_frio=1, contiene_caliente=0,
    hora_pedido=19, tiempo_preparacion_min=20, tipo_platillo="sushi",
)


class ReglasTests(TestCase):
    def test_pedido_base_es_posible_en_todos(self):
        for empaque in LIMITES:
            self.assertIsNone(razon_imposible(empaque, pedido_base()), empaque)

    def test_minutos_traslado(self):
        # 7 km a 20 km/h → 21 min.
        self.assertAlmostEqual(minutos_traslado(pedido_base(distancia_km=7)), 21)

    def test_distancia_maxima_del_empaque(self):
        p = pedido_base(distancia_km=6)
        self.assertIn("km", razon_imposible("bolsa_kraft", p))
        self.assertTrue(es_posible("caja_termica", p))
        self.assertIn("km", razon_imposible("caja_termica", pedido_base(distancia_km=11)))
        self.assertTrue(es_posible("kit_dual", pedido_base(distancia_km=11)))

    def test_sin_frio_ni_caliente_no_aplica_distancia(self):
        p = pedido_base(distancia_km=6, contiene_caliente=0)
        self.assertTrue(es_posible("bolsa_kraft", p))

    def test_peso(self):
        p = pedido_base(peso_kg=4)
        self.assertIn("pesa", razon_imposible("bolsa_kraft", p))
        self.assertTrue(es_posible("caja_termica", p))

    def test_liquido(self):
        self.assertIn("líquido", razon_imposible("bolsa_kraft", pedido_base(porcentaje_liquido=10)))
        p = pedido_base(porcentaje_liquido=60)
        self.assertIn("líquido", razon_imposible("caja_termica", p))
        self.assertTrue(es_posible("hermetico_sellado", p))

    def test_frio_y_caliente_solo_kit_dual(self):
        p = pedido_base(contiene_frio=1)
        for empaque in ("bolsa_kraft", "caja_termica", "hermetico_sellado"):
            self.assertIn("frío y caliente", razon_imposible(empaque, p))
        self.assertTrue(es_posible("kit_dual", p))

    def test_crujiente_lejos_no_hermetico(self):
        p = pedido_base(es_crujiente=1, distancia_km=6)
        self.assertIn("crujiente", razon_imposible("hermetico_sellado", p))
        self.assertTrue(es_posible("caja_termica", p))
        # Cerca, el hermético sí sirve.
        self.assertTrue(es_posible("hermetico_sellado", pedido_base(es_crujiente=1)))


class VentanaTests(TestCase):
    def test_ventana_sin_advertencia(self):
        p = pedido_base(distancia_km=7, hora_pedido=20, tiempo_preparacion_min=18)
        plan = CajaTermica().planear(p)
        self.assertEqual(plan["ventana"]["hora_listo"], "20:18")
        self.assertEqual(plan["ventana"]["inicio"], "20:39")
        self.assertEqual(plan["ventana"]["fin"], "20:54")
        self.assertEqual(plan["ventana"]["texto"], "20:39 - 20:54")
        self.assertEqual(plan["minutos_traslado"], 21)
        self.assertEqual(plan["distancia_km"], 7)
        self.assertIsNone(plan["advertencia"])  # 36 min ≤ 40

    def test_ventana_con_advertencia(self):
        p = pedido_base(distancia_km=7, porcentaje_liquido=60)
        plan = crear_empaque("hermetico_sellado").planear(p)
        self.assertIsNotNone(plan["advertencia"])  # 21 + 20 = 41 min > 40

    def test_ventana_corta(self):
        plan = BolsaKraft().planear(pedido_base())
        self.assertEqual(plan["ventana"]["hora_listo"], "13:15")
        self.assertEqual(plan["ventana"]["inicio"], "13:18")
        self.assertEqual(plan["ventana"]["fin"], "13:28")
        self.assertIsNone(plan["advertencia"])

    def test_ventana_pasa_de_medianoche(self):
        p = pedido_base(hora_pedido=23, tiempo_preparacion_min=40, distancia_km=5)
        plan = crear_empaque("hermetico_sellado").planear(p)
        self.assertEqual(plan["ventana"]["hora_listo"], "23:40")
        self.assertEqual(plan["ventana"]["inicio"], "23:55")
        self.assertEqual(plan["ventana"]["fin"], "00:15")

    def test_plan_trae_datos_del_empaque(self):
        plan = crear_empaque("hermetico_sellado").planear(pedido_base())
        self.assertEqual(plan["tiempo_max_calidad_min"], 40)
        self.assertIn("vertical", plan["indicacion"])
        self.assertGreater(plan["costo_empaque_mxn"], 0)

    def test_kit_dual_ajusta_indicacion(self):
        mixto = crear_empaque("kit_dual").planear(pedido_base(contiene_frio=1))
        solo_frio = crear_empaque("kit_dual").planear(PEDIDO_CORREGIDO)
        self.assertIn("caliente y lo frío", mixto["indicacion"])
        self.assertIn("gel refrigerante", solo_frio["indicacion"])


class EmpaquesTests(TestCase):
    def test_describir_empaques(self):
        fichas = describir_empaques()
        self.assertEqual([f["empaque"] for f in fichas], list(LIMITES))
        for ficha in fichas:
            for campo in ("nombre", "descripcion", "distancia_max_km", "tiempo_calidad_min",
                          "peso_kg", "liquido_max", "margen_min", "indicacion"):
                self.assertIn(campo, ficha)
            self.assertEqual(ficha["peso_kg"], LIMITES[ficha["empaque"]]["peso_kg"])

    def test_endpoint_empaques(self):
        respuesta = self.client.get("/empaques/api/empaques/")
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()["empaques"]
        self.assertEqual(len(datos), 4)
        kit = next(e for e in datos if e["empaque"] == "kit_dual")
        self.assertEqual(kit["distancia_max_km"], 14)


class ApiTests(TestCase):
    fixtures = ["catalogo"]

    def post(self, url, datos):
        return self.client.post(url, data=json.dumps(datos), content_type="application/json")

    def crear_pedido(self, **cambios):
        datos = {
            "platillo_id": 1, "cantidad": 2,
            "nombre_cliente": "Ana López", "direccion_envio": "Av. Madero Poniente 123, Centro",
            "latitud": LAT_8KM, "longitud": LNG_COCINA,
        }
        datos.update(cambios)
        return self.post("/empaques/api/pedidos/", datos)

    # ------------------------------------------------------------ catálogo y cocina

    def test_formulario_html(self):
        respuesta = self.client.get("/empaques/")
        self.assertContains(respuesta, "Recomendar tipo de empaque")

    def test_listado_platillos(self):
        datos = self.client.get("/empaques/api/platillos/").json()["platillos"]
        self.assertEqual(len(datos), 10)
        self.assertEqual(len({p["tipo_platillo"] for p in datos}), 8)

    def test_busqueda_platillos(self):
        datos = self.client.get("/empaques/api/platillos/?q=ramen").json()["platillos"]
        self.assertEqual(len(datos), 1)
        self.assertEqual(datos[0]["tipo_platillo"], "ramen")
        vacio = self.client.get("/empaques/api/platillos/?q=lasaña").json()["platillos"]
        self.assertEqual(vacio, [])

    def test_detalle_platillo(self):
        respuesta = self.client.get("/empaques/api/platillos/3/")
        self.assertEqual(respuesta.status_code, 200)
        self.assertIn("vegetariano", respuesta.json()["descripcion"])

    def test_detalle_platillo_404(self):
        respuesta = self.client.get("/empaques/api/platillos/999/")
        self.assertEqual(respuesta.status_code, 404)
        self.assertIn("error", respuesta.json())

    def test_cocina_fija_en_el_itm(self):
        datos = self.client.get("/empaques/api/cocina/").json()
        self.assertEqual((datos["latitud"], datos["longitud"]), (LAT_COCINA, LNG_COCINA))
        self.assertIn("Tecnológico de Morelia", datos["direccion"])
        self.assertEqual(datos["radio_reparto_km"], 15)
        # No se puede mover desde la API.
        respuesta = self.post("/empaques/api/cocina/", {"latitud": 20.67, "longitud": -103.35})
        self.assertEqual(respuesta.status_code, 405)
        self.assertEqual(Cocina.actual().latitud, LAT_COCINA)

    def test_cocina_sin_fila_usa_el_itm(self):
        Cocina.objects.all().delete()
        cocina = Cocina.actual()
        self.assertEqual((cocina.latitud, cocina.longitud), (LAT_COCINA, LNG_COCINA))

    def test_haversine(self):
        self.assertAlmostEqual(
            distancia_haversine_km(LAT_COCINA, LNG_COCINA, LAT_8KM, LNG_COCINA), 8, delta=0.05
        )

    # ------------------------------------------------------------ pedidos

    def test_crear_pedido_valido_calcula_distancia(self):
        respuesta = self.crear_pedido(interior="Depto 4", codigo_postal="58000")
        self.assertEqual(respuesta.status_code, 201)
        datos = respuesta.json()
        self.assertEqual(len(datos["folio"]), 8)
        self.assertEqual(datos["folio"], datos["folio"].upper())
        self.assertEqual(datos["estado"], "pendiente")
        self.assertEqual(datos["total_mxn"], 298.0)  # 2 × 149
        self.assertAlmostEqual(datos["distancia_km"], 8, delta=0.05)
        self.assertNotIn("etiqueta_direccion", datos)
        self.assertEqual(datos["interior"], "Depto 4")
        self.assertIsNone(datos["recomendacion"])

    def test_crear_pedido_fuera_de_zona(self):
        respuesta = self.crear_pedido(latitud=LAT_20KM)
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("solo repartimos", respuesta.json()["error"])
        self.assertEqual(Pedido.objects.count(), 0)

    def test_crear_pedido_errores(self):
        casos = [
            {"cantidad": 0},
            {"cantidad": "dos"},
            {"nombre_cliente": "  "},
            {"direccion_envio": ""},
            {"platillo_id": 999},
            {"latitud": "norte"},
        ]
        for cambio in casos:
            respuesta = self.crear_pedido(**cambio)
            self.assertEqual(respuesta.status_code, 400, cambio)
            self.assertIn("error", respuesta.json())

    def test_crear_pedido_platillo_no_disponible(self):
        Platillo.objects.filter(pk=1).update(disponible=False)
        self.assertEqual(self.crear_pedido().status_code, 400)

    def test_crear_pedido_faltan_campos_y_json_invalido(self):
        respuesta = self.post("/empaques/api/pedidos/", {"platillo_id": 1})
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("latitud", respuesta.json()["campos"])
        respuesta = self.client.post(
            "/empaques/api/pedidos/", data="{no es json", content_type="application/json"
        )
        self.assertEqual(respuesta.status_code, 400)

    def test_listado_sin_simulaciones(self):
        self.crear_pedido()
        self.post("/empaques/api/recomendar/", PEDIDO_CORREGIDO)  # crea una simulación
        self.assertEqual(Pedido.objects.count(), 2)
        datos = self.client.get("/empaques/api/pedidos/").json()["pedidos"]
        self.assertEqual(len(datos), 1)
        self.assertEqual(datos[0]["estado"], "pendiente")

    def test_consulta_por_folio(self):
        folio = self.crear_pedido().json()["folio"]
        respuesta = self.client.get(f"/empaques/api/pedidos/{folio}/")
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["platillo"]["nombre"], "Hamburguesa clásica con papas")
        self.assertEqual(datos["platillo"]["tiempo_preparacion_min"], 15)
        self.assertEqual(datos["latitud"], LAT_8KM)
        self.assertEqual(
            self.client.get(f"/empaques/api/pedidos/{folio.lower()}/").status_code, 200
        )

    def test_consulta_folio_inexistente(self):
        respuesta = self.client.get("/empaques/api/pedidos/ZZZZ0000/")
        self.assertEqual(respuesta.status_code, 404)
        self.assertIn("error", respuesta.json())

    # ------------------------------------------------------------ recomendar

    def test_recomendacion_de_pedido_no_lo_envia(self):
        folio = self.crear_pedido().json()["folio"]  # 2 hamburguesas a ~8 km
        respuesta = self.client.get(f"/empaques/api/pedidos/{folio}/recomendacion/")
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["estado"], "pendiente")
        self.assertEqual(datos["empaque_recomendado"], datos["empaque"])
        self.assertAlmostEqual(datos["entradas"]["distancia_km"], 8, delta=0.05)
        self.assertEqual(datos["entradas"]["num_platillos"], 2)
        self.assertEqual(datos["entradas"]["tipo_platillo"], "hamburguesas")
        self.assertEqual(len(datos["opciones"]), 4)
        recomendadas = [o for o in datos["opciones"] if o["recomendado"]]
        self.assertEqual([o["empaque"] for o in recomendadas], [datos["empaque"]])
        for opcion in datos["opciones"]:
            self.assertEqual(opcion["posible"], opcion["razon"] is None)
            self.assertEqual(opcion["posible"], opcion["plan"] is not None)
        # A 8 km la bolsa kraft no conserva la temperatura.
        kraft = next(o for o in datos["opciones"] if o["empaque"] == "bolsa_kraft")
        self.assertFalse(kraft["posible"])
        # Consultar no cambia nada.
        pedido = Pedido.objects.get(folio=folio)
        self.assertEqual(pedido.estado, "pendiente")
        self.assertEqual(pedido.empaque, "")

    def test_enviar_pedido_con_el_recomendado(self):
        folio = self.crear_pedido().json()["folio"]
        recomendado = self.client.get(f"/empaques/api/pedidos/{folio}/recomendacion/").json()["empaque"]
        respuesta = self.post(f"/empaques/api/pedidos/{folio}/enviar/", {})
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["estado"], "enviado")
        self.assertEqual(datos["empaque"], recomendado)
        self.assertIsNotNone(datos["enviado_en"])

        detalle = self.client.get(f"/empaques/api/pedidos/{folio}/").json()
        self.assertEqual(detalle["recomendacion"]["empaque"], recomendado)
        self.assertEqual(detalle["recomendacion"]["empaque_recomendado"], recomendado)
        self.assertIn("ventana", detalle["recomendacion"]["plan"])

    def test_enviar_pedido_con_otro_empaque(self):
        folio = self.crear_pedido().json()["folio"]
        previa = self.client.get(f"/empaques/api/pedidos/{folio}/recomendacion/").json()
        otro = next(o for o in previa["opciones"] if o["posible"] and not o["recomendado"])
        datos = self.post(f"/empaques/api/pedidos/{folio}/enviar/", {"empaque": otro["empaque"]}).json()
        self.assertEqual(datos["empaque"], otro["empaque"])
        self.assertEqual(datos["empaque_recomendado"], previa["empaque"])
        self.assertEqual(datos["plan"]["empaque"], otro["empaque"])
        self.assertIn("el administrador eligió", datos["motivo"])
        pedido = Pedido.objects.get(folio=folio)
        self.assertEqual((pedido.empaque, pedido.empaque_recomendado), (otro["empaque"], previa["empaque"]))

    def test_enviar_pedido_empaque_imposible_400(self):
        folio = self.crear_pedido().json()["folio"]  # ~8 km: la bolsa kraft no llega
        respuesta = self.post(f"/empaques/api/pedidos/{folio}/enviar/", {"empaque": "bolsa_kraft"})
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("hasta 3 km", respuesta.json()["error"])
        self.assertEqual(Pedido.objects.get(folio=folio).estado, "pendiente")
        desconocido = self.post(f"/empaques/api/pedidos/{folio}/enviar/", {"empaque": "caja_magica"})
        self.assertEqual(desconocido.status_code, 400)

    def test_enviar_pedido_dos_veces_409(self):
        folio = self.crear_pedido().json()["folio"]
        self.post(f"/empaques/api/pedidos/{folio}/enviar/", {})
        self.assertEqual(self.post(f"/empaques/api/pedidos/{folio}/enviar/", {}).status_code, 409)
        self.assertEqual(
            self.client.get(f"/empaques/api/pedidos/{folio}/recomendacion/").status_code, 409
        )

    def test_enviar_simulacion_409_e_inexistente_404(self):
        folio = self.post("/empaques/api/recomendar/", PEDIDO_CORREGIDO).json()["folio"]
        self.assertEqual(self.post(f"/empaques/api/pedidos/{folio}/enviar/", {}).status_code, 409)
        self.assertEqual(self.post("/empaques/api/pedidos/ABCDEF12/enviar/", {}).status_code, 404)
        self.assertEqual(
            self.client.get("/empaques/api/pedidos/ABCDEF12/recomendacion/").status_code, 404
        )

    def test_recomendar_con_folio_ya_no_envia(self):
        folio = self.crear_pedido().json()["folio"]
        respuesta = self.post("/empaques/api/recomendar/", {**PEDIDO_CORREGIDO, "folio": folio})
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(Pedido.objects.get(folio=folio).estado, "pendiente")

    def test_recomendar_sin_folio_crea_simulacion(self):
        respuesta = self.post("/empaques/api/recomendar/", PEDIDO_CORREGIDO)
        self.assertEqual(respuesta.status_code, 201)
        datos = respuesta.json()
        self.assertEqual(datos["estado"], "simulacion")
        pedido = Pedido.objects.get(folio=datos["folio"])
        self.assertIsNone(pedido.platillo)
        self.assertEqual(pedido.estado, "simulacion")
        self.assertEqual(pedido.distancia_km, 8)

    def test_recomendar_corregido_por_reglas(self):
        datos = self.post("/empaques/api/recomendar/", PEDIDO_CORREGIDO).json()
        self.assertEqual(datos["preferido_por_modelo"], "bolsa_kraft")
        self.assertTrue(datos["corregido_por_reglas"])
        self.assertNotEqual(datos["empaque"], "bolsa_kraft")
        self.assertEqual(datos["descartados"][0]["empaque"], "bolsa_kraft")
        self.assertIn("hasta 3 km", datos["descartados"][0]["razon"])
        for campo in ("confianza", "ranking", "proceso", "plan", "motivo"):
            self.assertIn(campo, datos)
        self.assertEqual(len(datos["proceso"]), 6)
        self.assertIn("texto", datos["plan"]["ventana"])

    def test_recomendar_errores_400(self):
        url = "/empaques/api/recomendar/"
        respuesta = self.client.post(url, data="no-json", content_type="application/json")
        self.assertEqual(respuesta.status_code, 400)

        incompleto = dict(PEDIDO_CORREGIDO)
        del incompleto["tipo_platillo"]
        respuesta = self.post(url, incompleto)
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["campos"], ["tipo_platillo"])

        casos = [
            {"distancia_km": "lejos"},
            {"distancia_km": 40},
            {"temp_servicio_c": 120},
            {"hora_pedido": 3},
            {"contiene_frio": 2},
            {"tipo_platillo": "lasaña"},
            {"modelo": "bosque"},
        ]
        for cambio in casos:
            respuesta = self.post(url, {**PEDIDO_CORREGIDO, **cambio})
            self.assertEqual(respuesta.status_code, 400, cambio)
            self.assertIn("error", respuesta.json())
        self.assertEqual(Pedido.objects.count(), 0)

    def test_recomendar_solo_post(self):
        self.assertEqual(self.client.get("/empaques/api/recomendar/").status_code, 405)


class DireccionesTests(TestCase):
    """La geocodificación se prueba sin internet: se simula la respuesta de Nominatim."""

    fixtures = ["catalogo"]

    def setUp(self):
        geocodificador.buscar.cache_clear()
        geocodificador.inversa.cache_clear()

    RESPUESTA = {
        "lat": "19.70300", "lon": "-101.19200", "name": "Avenida Madero",
        "address": {"road": "Avenida Madero Poniente", "house_number": "123",
                    "suburb": "Centro", "postcode": "58000"},
    }

    def test_buscar_direccion_escrita(self):
        with mock.patch.object(geocodificador, "_pedir", return_value=[self.RESPUESTA]) as pedir:
            respuesta = self.client.get("/empaques/api/direcciones/buscar/", {"q": "Av. Madero Poniente 123"})
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["calle"], "Avenida Madero Poniente 123, Centro")
        self.assertEqual(datos["codigo_postal"], "58000")
        self.assertAlmostEqual(datos["latitud"], 19.703)
        self.assertGreater(datos["distancia_km"], 0)
        # La búsqueda se acota a Morelia y a una caja alrededor de la cocina.
        parametros = pedir.call_args.args[1]
        self.assertIn("Morelia", parametros["q"])
        self.assertEqual(parametros["bounded"], 1)

    def test_buscar_direccion_no_encontrada(self):
        with mock.patch.object(geocodificador, "_pedir", return_value=[]):
            respuesta = self.client.get("/empaques/api/direcciones/buscar/", {"q": "Calle que no existe 999"})
        self.assertEqual(respuesta.status_code, 404)

    def test_buscar_direccion_muy_corta(self):
        self.assertEqual(self.client.get("/empaques/api/direcciones/buscar/", {"q": "Av"}).status_code, 400)

    def test_buscar_sin_servicio(self):
        falla = geocodificador.GeocodificadorNoDisponible("sin red")
        with mock.patch.object(geocodificador, "_pedir", side_effect=falla):
            respuesta = self.client.get("/empaques/api/direcciones/buscar/", {"q": "Av. Madero 123"})
        self.assertEqual(respuesta.status_code, 503)

    def test_direccion_inversa(self):
        with mock.patch.object(geocodificador, "_pedir", return_value=self.RESPUESTA):
            respuesta = self.client.get("/empaques/api/direcciones/inversa/", {"lat": "19.703", "lng": "-101.192"})
        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.json()["codigo_postal"], "58000")

    def test_direccion_inversa_coordenadas_invalidas(self):
        respuesta = self.client.get("/empaques/api/direcciones/inversa/", {"lat": "x", "lng": "1"})
        self.assertEqual(respuesta.status_code, 400)

    def test_buscar_prefiere_el_tramo_mas_cercano(self):
        lejos = {**self.RESPUESTA, "lat": "19.6815", "lon": "-101.3448", "address": {"road": "Avenida Madero"}}
        cerca = {**self.RESPUESTA, "lat": "19.7030", "lon": "-101.1920", "address": {"road": "Avenida Madero"}}
        with mock.patch.object(geocodificador, "_pedir", return_value=[lejos, cerca]):
            datos = self.client.get("/empaques/api/direcciones/buscar/", {"q": "Av. Madero 500"}).json()
        self.assertAlmostEqual(datos["latitud"], 19.703)
        self.assertLess(datos["distancia_km"], 15)


# ====================================================================== Asistente (Proyecto 2)


class TextoAsistenteTests(TestCase):
    def test_saca_folio_y_filtros(self):
        from .asistente import extraer_filtros, normalizar, sacar_folio

        self.assertEqual(sacar_folio("donde está a1a244d1?"), "A1A244D1")
        self.assertIsNone(sacar_folio("quiero un postre"))
        # «cafecafe» son 8 letras hexadecimales pero sin dígitos: no es folio.
        self.assertIsNone(sacar_folio("cafecafe"))
        self.assertEqual(normalizar("Térmica"), "termica")
        filtros = extraer_filtros("tacos crujientes de menos de 100 baratos")
        self.assertEqual(filtros, {
            "tipos": ["tacos"], "caracteristicas": ["crujiente"], "precio_max": 100, "orden": "barato",
        })


class ClasificadorAsistenteTests(TestCase):
    """Los .joblib entrenados reconocen frases típicas y el corpus responde."""

    def test_intenciones_basicas(self):
        from .asistente import InterpreteSklearn

        interprete = InterpreteSklearn()
        casos = {
            "hola": "saludo",
            "muchas gracias": "agradecimiento",
            "donde esta mi pedido D2757CBE": "rastreo_folio",
            "por que me salio caja termica": "pregunta_empaque",
            "que es el kit dual": "informacion",
            "tienen tacos": "buscar_producto",
            "hasta donde reparten": "informacion",
            "que empaque me conviene para 3 ramen a 9 km": "recomendar_empaque",
            "receta de pastel": "fuera_dominio",
        }
        for frase, esperada in casos.items():
            with self.subTest(frase=frase):
                self.assertEqual(interprete.interpretar(frase).intencion, esperada)

    def test_corpus_encuentra_el_documento(self):
        from .asistente import BuscadorCorpus

        buscador = BuscadorCorpus()
        self.assertEqual(buscador.buscar("que es la ventana de entrega", k=1)[0].documento, "ventana_y_entregas")
        self.assertEqual(buscador.buscar("hasta donde reparten", k=1)[0].documento, "zonas_y_cobertura")


class AsistenteApiTests(TestCase):
    fixtures = ["catalogo"]
    URL = "/empaques/api/asistente/"

    def post(self, url, datos):
        return self.client.post(url, data=json.dumps(datos), content_type="application/json")

    def preguntar(self, mensaje, folio=None):
        cuerpo = {"mensaje": mensaje}
        if folio:
            cuerpo["folio_contexto"] = folio
        respuesta = self.post(self.URL, cuerpo)
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        for clave in ("intencion", "intencion_modelo", "confianza", "respuesta", "folio",
                      "pedido", "platillos", "fuentes", "acciones", "sugerencias"):
            self.assertIn(clave, datos)
        return datos

    def pedido_sushi_8km(self):
        """Sushi (platillo 4) a 8 km: el recomendador lo corrige a kit dual."""
        return self.post("/empaques/api/pedidos/", {
            "platillo_id": 4, "cantidad": 2, "nombre_cliente": "Carla",
            "direccion_envio": "Av. Morelos 45", "latitud": LAT_8KM, "longitud": LNG_COCINA,
        }).json()["folio"]

    def test_saludo_y_bitacora(self):
        from .models import ConsultaAsistente

        datos = self.preguntar("hola buenas")
        self.assertEqual(datos["intencion"], "saludo")
        self.assertTrue(datos["sugerencias"])
        consulta = ConsultaAsistente.objects.get()
        self.assertEqual(consulta.mensaje, "hola buenas")
        self.assertEqual(consulta.intencion, "saludo")
        self.assertGreater(consulta.confianza, 0.3)

    def test_validaciones(self):
        self.assertEqual(self.client.post(self.URL, "no json", content_type="application/json").status_code, 400)
        self.assertEqual(self.client.get(self.URL).status_code, 405)
        self.assertEqual(self.post(self.URL, {"mensaje": "   "}).status_code, 400)
        self.assertEqual(self.post(self.URL, {"mensaje": "a" * 501}).status_code, 400)

    def test_rastreo_sin_folio_pide_folio(self):
        datos = self.preguntar("quiero rastrear mi pedido")
        self.assertEqual(datos["intencion"], "rastreo_folio")
        self.assertIsNone(datos["folio"])
        self.assertEqual(datos["acciones"][0]["tipo"], "abrir_pedidos")

    def test_folio_inexistente_no_inventa(self):
        datos = self.preguntar("donde esta mi pedido 0000ABCD")
        self.assertIn("No encontré", datos["respuesta"])
        self.assertIsNone(datos["pedido"])

    def test_simulacion_se_trata_como_folio_inexistente(self):
        sim = self.post("/empaques/api/recomendar/", pedido_base()).json()["folio"]
        datos = self.preguntar(f"como va mi pedido {sim}")
        self.assertIn("No encontré", datos["respuesta"])

    def test_pedido_pendiente_no_tiene_empaque(self):
        folio = self.pedido_sushi_8km()
        with mock.patch("empaques.views.obtener_recomendador") as recomendador:
            rastreo = self.preguntar(f"como va mi pedido {folio}")
            porque = self.preguntar("por que me pusieron ese empaque", folio=folio)
            recomendador.assert_not_called()
        self.assertIn("pendiente", rastreo["respuesta"])
        self.assertEqual(rastreo["pedido"]["estado"], "pendiente")
        self.assertIsNone(rastreo["pedido"]["empaque"])
        self.assertEqual(porque["intencion"], "pregunta_empaque")
        self.assertIn("pendiente", porque["respuesta"])
        self.assertEqual(Pedido.objects.get(folio=folio).estado, Pedido.PENDIENTE)

    def test_explica_la_decision_guardada(self):
        folio = self.pedido_sushi_8km()
        enviado = self.post(f"/empaques/api/pedidos/{folio}/enviar/", {}).json()
        self.assertTrue(enviado["corregido_por_reglas"])

        with mock.patch("empaques.views.obtener_recomendador") as recomendador:
            datos = self.preguntar(f"por que mi pedido {folio} va en kit dual")
            rastreo = self.preguntar("y a que hora llega?", folio=folio)
            recomendador.assert_not_called()
        self.assertEqual(datos["intencion"], "pregunta_empaque")
        self.assertIn("kit dual", datos["respuesta"])
        # Al comprador no se le menciona el filtro interno: solo el modelo.
        self.assertNotIn("bolsa kraft", datos["respuesta"])
        self.assertNotIn("regla", datos["respuesta"].lower())
        self.assertIn("modelo", datos["respuesta"])
        self.assertEqual(datos["pedido"]["empaque"], "kit_dual")
        self.assertTrue(datos["pedido"]["corregido_por_reglas"])
        self.assertEqual(datos["acciones"], [{"tipo": "ver_folio", "etiqueta": "Ver mi pedido", "folio": folio}])
        self.assertEqual(rastreo["intencion"], "rastreo_folio")
        self.assertIn(enviado["plan"]["ventana"]["inicio"], rastreo["respuesta"])

    def test_recomendar_empaque_no_decide(self):
        with mock.patch("empaques.views.obtener_recomendador") as recomendador:
            datos = self.preguntar("que empaque me conviene para 3 ramen a 9 km")
            recomendador.assert_not_called()
        self.assertEqual(datos["intencion"], "recomendar_empaque")
        self.assertIn("recomendador", datos["respuesta"])
        self.assertEqual([p["nombre"] for p in datos["platillos"]], ["Ramen tonkotsu"])
        self.assertEqual([a["tipo"] for a in datos["acciones"]], ["pedir_platillo", "ver_catalogo"])

    def test_buscar_producto_usa_el_catalogo(self):
        datos = self.preguntar("tienen tacos baratos")
        self.assertEqual(datos["intencion"], "buscar_producto")
        self.assertEqual([p["nombre"] for p in datos["platillos"]],
                         ["Tacos dorados de papa", "Tacos al pastor (orden de 4)"])

    def test_informacion_cita_la_fuente(self):
        datos = self.preguntar("hasta donde reparten")
        self.assertEqual(datos["intencion"], "informacion")
        self.assertIn("15 km", datos["respuesta"])
        self.assertEqual(datos["fuentes"][0]["documento"], "zonas_y_cobertura")

    def test_fuera_de_dominio(self):
        datos = self.preguntar("cual es la capital de francia")
        self.assertEqual(datos["intencion"], "fuera_dominio")
        self.assertTrue(datos["sugerencias"])

    def test_sin_modelo_responde_503(self):
        with mock.patch("empaques.views.obtener_asistente", side_effect=FileNotFoundError("falta")):
            respuesta = self.post(self.URL, {"mensaje": "hola"})
        self.assertEqual(respuesta.status_code, 503)
