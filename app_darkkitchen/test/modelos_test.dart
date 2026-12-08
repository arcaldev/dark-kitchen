import 'dart:convert';

import 'package:app_darkkitchen/models/pedido.dart';
import 'package:app_darkkitchen/models/platillo.dart';
import 'package:app_darkkitchen/models/recomendacion.dart';
import 'package:app_darkkitchen/models/asistente.dart';
import 'package:app_darkkitchen/providers/chat_provider.dart';
import 'package:app_darkkitchen/screens/admin/ordenes_admin_screen.dart';
import 'package:app_darkkitchen/services/api_service.dart';
import 'package:app_darkkitchen/services/ubicacion_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// JSON tal como lo regresa el backend Django.
const platilloJson = {
  'id': 3,
  'nombre': 'Ramen tonkotsu',
  'tipo_platillo': 'ramen',
  'peso_kg': 0.75,
  'temp_servicio_c': 80.0,
  'porcentaje_liquido': 65.0,
  'es_crujiente': 0,
  'es_frio': 0,
  'tiempo_preparacion_min': 14,
  'precio_mxn': 175.0,
  'disponible': true,
  'descripcion': 'Caldo de hueso de cerdo… No es vegetariano.',
};

const planJson = {
  'empaque': 'kit_dual',
  'nombre': 'Kit dual',
  'distancia_km': 7.3,
  'minutos_traslado': 22,
  'costo_empaque_mxn': 25.0,
  'indicacion': 'acomodar lo caliente y lo frío en compartimentos separados',
  'tiempo_max_calidad_min': 50,
  'ventana': {
    'hora_listo': '19:19',
    'inicio': '19:42',
    'fin': '19:56',
    'margen_min': 15,
    'texto': '19:42 - 19:56',
  },
  'advertencia': null,
};

const recomendarJson = {
  'empaque': 'kit_dual',
  'motivo': 'árbol de decisión, confianza 2%; se descartó hermetico_sellado porque …',
  'modelo': 'arbol',
  'modelo_nombre': 'Árbol de decisión',
  'preferido_por_modelo': 'hermetico_sellado',
  'confianza': 0.015,
  'corregido_por_reglas': true,
  'ranking': [
    {'empaque': 'hermetico_sellado', 'confianza': 0.97},
    {'empaque': 'caja_termica', 'confianza': 0.015},
    {'empaque': 'kit_dual', 'confianza': 0.015},
    {'empaque': 'bolsa_kraft', 'confianza': 0.0},
  ],
  'descartados': [
    {
      'empaque': 'hermetico_sellado',
      'confianza': 0.97,
      'razon': 'es crujiente y el viaje es largo: el vapor encerrado lo humedece',
    },
  ],
  'proceso': [
    {'paso': 1, 'titulo': 'Pedido recibido', 'detalle': '…'},
    {'paso': 3, 'titulo': 'Ranking del modelo', 'detalle': '…', 'ranking': []},
  ],
  'plan': planJson,
  'folio': 'A1B2C3D4',
  'estado': 'enviado',
  'enviado_en': '2026-12-02T19:20:00-06:00',
};

void main() {
  group('fromJson', () {
    test('Platillo', () {
      final p = Platillo.fromJson(platilloJson);
      expect(p.id, 3);
      expect(p.tipoPlatillo, 'ramen');
      expect(p.porcentajeLiquido, 65.0);
      expect(p.esCrujiente, isFalse);
      expect(p.esFrio, isFalse);
      expect(p.precioMxn, 175.0);
    });

    test('Recomendacion desde POST recomendar', () {
      final r = Recomendacion.fromJson(recomendarJson);
      expect(r.empaque, 'kit_dual');
      expect(r.preferidoPorModelo, 'hermetico_sellado');
      expect(r.corregidoPorReglas, isTrue);
      expect(r.ranking, hasLength(4));
      expect(r.ranking.first.confianza, 0.97);
      expect(r.descartados.single.razon, contains('crujiente'));
      expect(r.proceso, hasLength(2));
      expect(r.plan!.ventana.texto, '19:42 - 19:56');
      expect(r.plan!.distanciaKm, 7.3);
      expect(r.plan!.advertencia, isNull);
      expect(r.folio, 'A1B2C3D4');
      expect(r.estado, 'enviado');
      expect(r.enviadoEn, isNotNull);
    });

    test('Pedido pendiente sin recomendación', () {
      final p = Pedido.fromJson({
        'folio': 'FFEE0011',
        'estado': 'pendiente',
        'platillo': platilloJson,
        'cantidad': 2,
        'nombre_cliente': 'Ana',
        'direccion_envio': 'Av. Madero Poniente 123',
        'interior': '4B',
        'codigo_postal': '58000',
        'latitud': 19.72176,
        'longitud': -101.18532,
        'distancia_km': 2.75,
        'total_mxn': 350.0,
        'creado': '2026-12-02T14:05:00-06:00',
        'enviado_en': null,
        'recomendacion': null,
      });
      expect(p.estaPendiente, isTrue);
      expect(p.platillo!.nombre, 'Ramen tonkotsu');
      expect(p.recomendacion, isNull);
      expect(p.distanciaKm, 2.75);
      expect(p.tieneUbicacion, isTrue);
      expect(p.direccionCompleta, 'Av. Madero Poniente 123, int. 4B, CP 58000');
    });

    test('Pedido enviado con recomendación guardada (sin proceso)', () {
      final p = Pedido.fromJson({
        'folio': 'A1B2C3D4',
        'estado': 'enviado',
        'platillo': platilloJson,
        'cantidad': 1,
        'nombre_cliente': 'Luis',
        'direccion_envio': 'Calle 5',
        'total_mxn': 175,
        'creado': '2026-12-02T19:00:00-06:00',
        'enviado_en': '2026-12-02T19:20:00-06:00',
        'recomendacion': {
          'empaque': 'kit_dual',
          'preferido_por_modelo': 'hermetico_sellado',
          'confianza': 0.015,
          'corregido_por_reglas': true,
          'motivo': '…',
          'ranking': recomendarJson['ranking'],
          'descartados': recomendarJson['descartados'],
          'plan': planJson,
          'entradas': {'distancia_km': 9},
        },
      });
      expect(p.estaEnviado, isTrue);
      expect(p.recomendacion!.empaque, 'kit_dual');
      expect(p.recomendacion!.proceso, isEmpty);
      expect(p.recomendacion!.plan!.ventana.inicio, '19:42');
    });
  });

  group('formulario del administrador', () {
    test('lee la vista previa con las opciones de empaque', () {
      final plan = recomendarJson['plan'] as Map<String, dynamic>;
      final r = Recomendacion.fromJson({
        ...recomendarJson,
        'empaque_recomendado': recomendarJson['empaque'],
        'estado': 'pendiente',
        'opciones': [
          {'empaque': 'caja_termica', 'confianza': 0.7, 'recomendado': true, 'posible': true, 'razon': null, 'plan': plan},
          {'empaque': 'bolsa_kraft', 'confianza': 0.2, 'recomendado': false, 'posible': false, 'razon': 'hasta 3 km', 'plan': null},
        ],
      });
      expect(r.opciones, hasLength(2));
      expect(r.opciones.first.recomendado, isTrue);
      expect(r.opciones.first.plan, isNotNull);
      expect(r.opciones.last.posible, isFalse);
      expect(r.opciones.last.razon, 'hasta 3 km');
      expect(r.cambiadoPorAdministrador, isFalse);
    });

    test('distingue el empaque elegido por el administrador', () {
      final r = Recomendacion.fromJson({...recomendarJson, 'empaque': 'kit_dual', 'empaque_recomendado': 'caja_termica'});
      expect(r.cambiadoPorAdministrador, isTrue);
      expect(r.empaqueRecomendado, 'caja_termica');
      // Lo guardado antes de este cambio no trae empaque_recomendado.
      expect(Recomendacion.fromJson(recomendarJson).cambiadoPorAdministrador, isFalse);
    });

    test('ordena los pendientes primero', () {
      Pedido p(String folio, String estado) => Pedido.fromJson(
            {'folio': folio, 'estado': estado, 'platillo': null, 'total_mxn': 0},
          );
      final ordenados = pendientesPrimero([p('A', 'enviado'), p('B', 'pendiente'), p('C', 'enviado')]);
      expect(ordenados.map((e) => e.folio), ['B', 'A', 'C']);
    });
  });

  group('ApiService', () {
    test('ubica la dirección escrita (calle + CP) en el mapa', () async {
      final cliente = MockClient((request) async {
        expect(request.url.path, '/empaques/api/direcciones/buscar/');
        expect(request.url.queryParameters['q'], 'Av. Madero Poniente 123, 58000');
        return http.Response(
          jsonEncode({
            'calle': 'Avenida Madero Poniente 123, Centro',
            'codigo_postal': '58000',
            'latitud': 19.703,
            'longitud': -101.192,
            'distancia_km': 2.1,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final ubicacion = UbicacionService(ApiService('http://servidor', cliente: cliente));
      final lugar = await ubicacion.buscar(' Av. Madero Poniente 123 ', codigoPostal: '58000');
      expect(lugar.latitud, 19.703);
      expect(lugar.codigoPostal, '58000');
    });

    test('dirección inexistente → ApiException 404', () async {
      final cliente = MockClient((_) async => http.Response(
            jsonEncode({'error': 'no encontramos esa dirección en Morelia'}),
            404,
          ));
      final ubicacion = UbicacionService(ApiService('http://servidor', cliente: cliente));
      expect(
        () => ubicacion.buscar('Calle inventada 999'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
    });

    test('muestra el "error" del backend en un 409', () async {
      final cliente = MockClient((request) async {
        expect(request.url.path, '/empaques/api/pedidos/A1B2C3D4/enviar/');
        expect(jsonDecode(request.body)['empaque'], 'caja_termica');
        return http.Response(
          jsonEncode({'error': 'el pedido A1B2C3D4 ya fue enviado', 'estado': 'enviado'}),
          409,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final api = ApiService('http://servidor', cliente: cliente);
      expect(
        () => api.enviarPedido('A1B2C3D4', 'caja_termica'),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 409)
            .having((e) => e.mensaje, 'mensaje', contains('ya fue enviado'))),
      );
    });

    test('lista campos faltantes en un 400', () async {
      final cliente = MockClient((_) async => http.Response(
            jsonEncode({'error': 'faltan campos', 'campos': ['peso_kg', 'tipo_platillo']}),
            400,
          ));
      final api = ApiService('http://servidor', cliente: cliente);
      expect(
        () => api.recomendar({}),
        throwsA(isA<ApiException>().having((e) => e.mensaje, 'mensaje', 'faltan campos: peso_kg, tipo_platillo')),
      );
    });

    test('decodifica acentos en UTF-8 y busca con ?q=', () async {
      final cliente = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'ramen');
        return http.Response.bytes(
          utf8.encode(jsonEncode({'platillos': [platilloJson]})),
          200,
        );
      });
      final platillos =
          await ApiService('http://servidor', cliente: cliente).obtenerPlatillos(busqueda: 'ramen');
      expect(platillos.single.descripcion, contains('vegetariano'));
    });
    test('crearPedido manda las coordenadas y muestra el 400 de fuera de zona', () async {
      final cliente = MockClient((request) async {
        final cuerpo = jsonDecode(request.body) as Map<String, dynamic>;
        expect(request.url.path, '/empaques/api/pedidos/');
        expect(cuerpo['latitud'], 20.0);
        expect(cuerpo['longitud'], -99.1);
        expect(cuerpo.containsKey('etiqueta_direccion'), isFalse);
        expect(cuerpo.containsKey('distancia_km'), isFalse);
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'error': 'la dirección está a 18.7 km de la cocina; solo repartimos hasta 15 km',
            'distancia_km': 18.7,
          })),
          400,
        );
      });
      final api = ApiService('http://servidor', cliente: cliente);
      expect(
        () => api.crearPedido(
          platilloId: 3,
          cantidad: 1,
          nombreCliente: 'Ana',
          direccionEnvio: 'Calle 1',
          latitud: 20.0,
          longitud: -99.1,
        ),
        throwsA(isA<ApiException>().having((e) => e.mensaje, 'mensaje', contains('solo repartimos'))),
      );
    });

    test('obtenerCocina lee coordenadas y radio', () async {
      final cliente = MockClient((_) async => http.Response(
            jsonEncode({
              'nombre': 'CassyFood',
              'direccion': 'Centro',
              'latitud': 19.72176,
              'longitud': -101.18532,
              'radio_reparto_km': 15,
            }),
            200,
          ));
      final cocina = await ApiService('http://servidor', cliente: cliente).obtenerCocina();
      expect(cocina.latitud, 19.72176);
      expect(cocina.radioRepartoKm, 15);
    });
  });

  group('distancia', () {
    test('haversine igual que el servidor (0.0719° de latitud ≈ 8 km)', () {
      final d = distanciaKm(puntoItm, const LatLng(19.79366, -101.18532));
      expect(d, closeTo(7.99, 0.02));
    });

    test('texto en metros o kilómetros', () {
      expect(textoDistancia(0.45), '450 m');
      expect(textoDistancia(8.04), '8.0 km');
    });
  });

  group('asistente', () {
    // Misma forma que manda el servidor (RespuestaAsistente.a_dict()).
    Map<String, dynamic> respuesta(String intencion, String texto, {String? folio}) => {
          'intencion': intencion,
          'intencion_modelo': intencion,
          'confianza': 0.912,
          'respuesta': texto,
          'folio': folio,
          'pedido': folio == null
              ? null
              : {
                  'folio': folio,
                  'estado': 'enviado',
                  'empaque': 'kit_dual',
                  'platillo': 'Sushi California roll',
                  'cantidad': 2,
                  'minutos': 24,
                  'distancia_km': 8.0,
                  'llega_entre': '19:44 - 19:59',
                  'destino': 'Av. Morelos 45',
                  'corregido_por_reglas': true,
                },
          'platillos': [],
          'fuentes': [
            if (folio != null) {'documento': 'pedido', 'titulo': 'Registro del folio $folio'},
          ],
          'acciones': [
            if (folio != null) {'tipo': 'ver_folio', 'etiqueta': 'Ver seguimiento', 'folio': folio},
          ],
          'sugerencias': [],
        };

    test('RespuestaAsistente.fromJson con pedido, fuentes y acciones', () {
      final r = RespuestaAsistente.fromJson(respuesta('rastreo_folio', 'Ya salió', folio: 'BEC4EEDB'));
      expect(r.etiquetaIntencion, 'Rastreo de folio');
      expect(r.confianza, closeTo(0.912, 1e-9));
      expect(r.pedido!.empaque, 'kit_dual');
      expect(r.pedido!.llegaEntre, '19:44 - 19:59');
      expect(r.pedido!.corregidoPorReglas, isTrue);
      expect(r.fuentes.single.titulo, 'Registro del folio BEC4EEDB');
      expect(r.acciones.single.etiqueta, 'Ver seguimiento');
    });

    test('RespuestaAsistente.fromJson con platillos y pedir_platillo', () {
      final r = RespuestaAsistente.fromJson({
        ...respuesta('recomendar_empaque', 'Lo decide el recomendador'),
        'platillos': [platilloJson],
        'acciones': [
          {'tipo': 'pedir_platillo', 'etiqueta': 'Pedir Ramen tonkotsu', 'platillo_id': 3},
          {'tipo': 'ver_catalogo', 'etiqueta': 'Ver el menú'},
        ],
        'sugerencias': ['¿Qué es el kit dual?'],
      });
      expect(r.platillos.single.nombre, 'Ramen tonkotsu');
      expect(r.acciones.first.platilloId, 3);
      expect(r.pedido, isNull);
      expect(r.sugerencias, ['¿Qué es el kit dual?']);
    });

    test('preguntarAsistente manda el mensaje y el folio de contexto', () async {
      late Map<String, dynamic> cuerpo;
      final cliente = MockClient((request) async {
        expect(request.url.path, '/empaques/api/asistente/');
        cuerpo = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response.bytes(utf8.encode(jsonEncode(respuesta('rastreo_folio', 'Llega entre 19:44 y 19:59'))), 200);
      });
      final r = await ApiService('http://servidor', cliente: cliente)
          .preguntarAsistente('¿y a qué hora?', folioContexto: 'A1A244D1');
      expect(cuerpo, {'mensaje': '¿y a qué hora?', 'folio_contexto': 'A1A244D1'});
      expect(r.respuesta, contains('19:44'));
    });

    test('ChatProvider recuerda el folio y permite reintentar', () async {
      final enviados = <Map<String, dynamic>>[];
      var caido = false;
      final cliente = MockClient((request) async {
        if (caido) throw http.ClientException('sin red');
        final cuerpo = jsonDecode(request.body) as Map<String, dynamic>;
        enviados.add(cuerpo);
        return cuerpo['mensaje'] == 'como va 3A73AA46'
            ? http.Response.bytes(utf8.encode(jsonEncode(respuesta('rastreo_folio', 'Ya salió', folio: '3A73AA46'))), 200)
            : http.Response.bytes(utf8.encode(jsonEncode(respuesta('pregunta_empaque', 'Va en kit dual'))), 200);
      });
      final api = ApiService('http://servidor', cliente: cliente);
      final chat = ChatProvider();

      await chat.enviar('como va 3A73AA46', api);
      expect(chat.folioContexto, '3A73AA46');

      caido = true;
      await chat.enviar('por que ese empaque', api);
      final error = chat.mensajes.last;
      expect(error.esError, isTrue);

      caido = false;
      await chat.reintentar(error, api);
      expect(enviados.last, {'mensaje': 'por que ese empaque', 'folio_contexto': '3A73AA46'});
      expect(chat.mensajes.where((m) => m.esError), isEmpty);
      expect(chat.mensajes.where((m) => m.delComprador).length, 2);
      expect(chat.mensajes.last.texto, 'Va en kit dual');

      chat.reiniciar();
      expect(chat.mensajes, isEmpty);
      expect(chat.folioContexto, isNull);
    });
  });
}
