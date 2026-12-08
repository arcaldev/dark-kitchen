import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/cocina.dart';
import '../models/lugar.dart';
import '../models/pedido.dart';
import '../models/platillo.dart';
import '../models/recomendacion.dart';
import '../models/asistente.dart';

/// Error que las pantallas pueden mostrar tal cual al usuario.
class ApiException implements Exception {
  final String mensaje;
  final int? status;

  const ApiException(this.mensaje, {this.status});

  @override
  String toString() => mensaje;
}

/// Repositorio de la app: el ÚNICO lugar que conoce http, las rutas y el JSON
/// del backend. Las pantallas piden objetos (Platillo, Pedido, Recomendacion)
/// y reciben ApiException con un mensaje legible si algo falla.
class ApiService {
  final String baseUrl;
  final http.Client _cliente;

  ApiService(this.baseUrl, {http.Client? cliente}) : _cliente = cliente ?? http.Client();

  Uri _uri(String ruta, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl/empaques/api/$ruta').replace(queryParameters: query);

  // ------------------------------------------------------------ catálogo

  Future<List<Platillo>> obtenerPlatillos({String busqueda = ''}) async {
    final query = busqueda.trim().isEmpty ? null : {'q': busqueda.trim()};
    final datos = await _get(_uri('platillos/', query));
    return (datos['platillos'] as List<dynamic>)
        .map((e) => Platillo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Platillo> obtenerPlatillo(int id) async =>
      Platillo.fromJson(await _get(_uri('platillos/$id/')));

  // ------------------------------------------------------------ cocina y empaques

  /// La cocina está fija en el ITM Morelia; de ahí se miden todas las distancias.
  Future<Cocina> obtenerCocina() async => Cocina.fromJson(await _get(_uri('cocina/')));

  Future<List<FichaEmpaque>> obtenerEmpaques() async {
    final datos = await _get(_uri('empaques/'));
    return (datos['empaques'] as List<dynamic>)
        .map((e) => FichaEmpaque.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ------------------------------------------------------------ direcciones

  /// Dirección escrita → coordenadas (el servidor consulta OpenStreetMap
  /// y acota la búsqueda a Morelia). 404 si no la encuentra.
  Future<Lugar> buscarDireccion(String texto) async =>
      Lugar.fromJson(await _get(_uri('direcciones/buscar/', {'q': texto})));

  /// Coordenadas → calle y código postal.
  Future<Lugar> direccionDe(double latitud, double longitud) async => Lugar.fromJson(
        await _get(_uri('direcciones/inversa/', {'lat': '$latitud', 'lng': '$longitud'})),
      );

  // ------------------------------------------------------------ pedidos

  /// Crea el pedido con las coordenadas de entrega. El servidor calcula la
  /// distancia desde la cocina y rechaza (400) lo que quede fuera de zona.
  Future<Pedido> crearPedido({
    required int platilloId,
    required int cantidad,
    required String nombreCliente,
    required String direccionEnvio,
    required double latitud,
    required double longitud,
    String codigoPostal = '',
  }) async {
    final datos = await _post(_uri('pedidos/'), {
      'platillo_id': platilloId,
      'cantidad': cantidad,
      'nombre_cliente': nombreCliente,
      'direccion_envio': direccionEnvio,
      'codigo_postal': codigoPostal,
      'latitud': latitud,
      'longitud': longitud,
    });
    return Pedido.fromJson(datos);
  }

  Future<List<Pedido>> obtenerPedidos() async {
    final datos = await _get(_uri('pedidos/'));
    return (datos['pedidos'] as List<dynamic>)
        .map((e) => Pedido.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Pedido> obtenerPedido(String folio) async =>
      Pedido.fromJson(await _get(_uri('pedidos/${Uri.encodeComponent(folio.trim().toUpperCase())}/')));

  // ------------------------------------------------------------ recomendador

  /// Simulación del administrador con los 11 campos tecleados (no toca pedidos).
  Future<Recomendacion> recomendar(Map<String, dynamic> entradas) async =>
      Recomendacion.fromJson(await _post(_uri('recomendar/'), entradas));

  /// Recomendación de un pedido pendiente con los datos con que lo hizo el
  /// cliente. Solo consulta: el pedido sigue pendiente.
  Future<Recomendacion> recomendacionDePedido(String folio) async =>
      Recomendacion.fromJson(await _get(_uri('pedidos/${Uri.encodeComponent(folio)}/recomendacion/')));

  /// Envía el pedido en [empaque] (el recomendado u otro que permitan las reglas).
  Future<Recomendacion> enviarPedido(String folio, String empaque) async => Recomendacion.fromJson(
        await _post(_uri('pedidos/${Uri.encodeComponent(folio)}/enviar/'), {'empaque': empaque}),
      );

  // ------------------------------------------------------------ asistente

  /// Pregunta al asistente del comprador. [folioContexto] es el último folio
  /// de la conversación, para que «¿y por qué salió en kit dual?» no tenga que
  /// repetirlo. Los .joblib del asistente viven en Django, nunca en la app.
  Future<RespuestaAsistente> preguntarAsistente(String mensaje, {String? folioContexto}) async =>
      RespuestaAsistente.fromJson(await _post(_uri('asistente/'), {
        'mensaje': mensaje,
        'folio_contexto': ?folioContexto,
      }));

  // ------------------------------------------------------------ http

  Future<Map<String, dynamic>> _get(Uri uri) =>
      _enviar(() => _cliente.get(uri, headers: {'Accept': 'application/json'}));

  Future<Map<String, dynamic>> _post(Uri uri, Map<String, dynamic> cuerpo) => _enviar(
        () => _cliente.post(
          uri,
          headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
          body: jsonEncode(cuerpo),
        ),
      );

  Future<Map<String, dynamic>> _enviar(Future<http.Response> Function() peticion) async {
    final http.Response respuesta;
    try {
      respuesta = await peticion().timeout(Config.timeout);
    } on TimeoutException {
      throw ApiException(
        'El servidor tardó más de ${Config.timeout.inSeconds} s en responder. '
        'Revisa que Django esté corriendo en $baseUrl.',
      );
    } on SocketException {
      throw ApiException(
        'No se pudo conectar con $baseUrl. Revisa la URL en Ajustes y que el '
        'servidor esté corriendo con runserver 0.0.0.0:8000.',
      );
    } on http.ClientException {
      throw ApiException('No se pudo conectar con $baseUrl. Revisa la URL en Ajustes.');
    }

    Map<String, dynamic> datos;
    try {
      datos = jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw ApiException(
        'El servidor respondió algo que no es JSON (código ${respuesta.statusCode}).',
        status: respuesta.statusCode,
      );
    }

    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      return datos;
    }

    // 400, 404, 409, 503...: el backend siempre manda {"error": "..."}.
    var mensaje = datos['error'] as String? ?? 'Error ${respuesta.statusCode}';
    final campos = datos['campos'] as List<dynamic>?;
    if (campos != null && campos.isNotEmpty) {
      mensaje += ': ${campos.join(', ')}';
    }
    throw ApiException(mensaje, status: respuesta.statusCode);
  }
}
