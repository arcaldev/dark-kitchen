import 'platillo.dart';
import 'recomendacion.dart';

/// Pedido (orden) con folio, tal como lo manda GET /empaques/api/pedidos/.
class Pedido {
  static const pendiente = 'pendiente';
  static const enviado = 'enviado';
  static const simulacion = 'simulacion';

  final String folio;
  final String estado;
  final Platillo? platillo;
  final int cantidad;
  final String nombreCliente;
  final String direccionEnvio;
  final String interior;
  final String codigoPostal;
  final double? latitud;
  final double? longitud;
  final double? distanciaKm;
  final double totalMxn;
  final DateTime? creado;
  final DateTime? enviadoEn;
  final Recomendacion? recomendacion;

  const Pedido({
    required this.folio,
    required this.estado,
    required this.platillo,
    required this.cantidad,
    required this.nombreCliente,
    required this.direccionEnvio,
    required this.totalMxn,
    this.interior = '',
    this.codigoPostal = '',
    this.latitud,
    this.longitud,
    this.distanciaKm,
    this.creado,
    this.enviadoEn,
    this.recomendacion,
  });

  bool get estaPendiente => estado == pendiente;
  bool get estaEnviado => estado == enviado;
  bool get tieneUbicacion => latitud != null && longitud != null;

  /// Dirección en una línea: «Av. Juárez 123, int. 4B, CP 06000».
  String get direccionCompleta => [
        direccionEnvio,
        if (interior.isNotEmpty) 'int. $interior',
        if (codigoPostal.isNotEmpty) 'CP $codigoPostal',
      ].join(', ');

  factory Pedido.fromJson(Map<String, dynamic> json) {
    DateTime? fecha(String clave) {
      final valor = json[clave] as String?;
      return valor == null ? null : DateTime.parse(valor).toLocal();
    }

    double? numero(String clave) => (json[clave] as num?)?.toDouble();

    return Pedido(
      folio: json['folio'] as String,
      estado: json['estado'] as String,
      platillo: json['platillo'] == null
          ? null
          : Platillo.fromJson(json['platillo'] as Map<String, dynamic>),
      cantidad: json['cantidad'] as int? ?? 1,
      nombreCliente: json['nombre_cliente'] as String? ?? '',
      direccionEnvio: json['direccion_envio'] as String? ?? '',
      interior: json['interior'] as String? ?? '',
      codigoPostal: json['codigo_postal'] as String? ?? '',
      latitud: numero('latitud'),
      longitud: numero('longitud'),
      distanciaKm: numero('distancia_km'),
      totalMxn: (json['total_mxn'] as num? ?? 0).toDouble(),
      creado: fecha('creado'),
      enviadoEn: fecha('enviado_en'),
      recomendacion: json['recomendacion'] == null
          ? null
          : Recomendacion.fromJson(json['recomendacion'] as Map<String, dynamic>),
    );
  }
}
