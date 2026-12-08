import 'platillo.dart';

/// Respuesta de `POST /empaques/api/asistente/`.
class RespuestaAsistente {
  final String intencion;
  final String intencionModelo;
  final double confianza;
  final String respuesta;
  final String? folio;
  final PedidoResumen? pedido;
  final List<Platillo> platillos;
  final List<FuenteAsistente> fuentes;
  final List<AccionAsistente> acciones;
  final List<String> sugerencias;

  const RespuestaAsistente({
    required this.intencion,
    required this.respuesta,
    this.intencionModelo = '',
    this.confianza = 0,
    this.folio,
    this.pedido,
    this.platillos = const [],
    this.fuentes = const [],
    this.acciones = const [],
    this.sugerencias = const [],
  });

  factory RespuestaAsistente.fromJson(Map<String, dynamic> json) {
    List<T> lista<T>(String clave, T Function(Map<String, dynamic>) convertir) =>
        (json[clave] as List? ?? const []).whereType<Map<String, dynamic>>().map(convertir).toList();
    return RespuestaAsistente(
      intencion: (json['intencion'] as String?) ?? 'no_entendido',
      intencionModelo: (json['intencion_modelo'] as String?) ?? '',
      confianza: ((json['confianza'] as num?) ?? 0).toDouble(),
      respuesta: (json['respuesta'] as String?) ?? '',
      folio: json['folio'] as String?,
      pedido: json['pedido'] is Map<String, dynamic>
          ? PedidoResumen.fromJson(json['pedido'] as Map<String, dynamic>)
          : null,
      platillos: lista('platillos', Platillo.fromJson),
      fuentes: lista('fuentes', FuenteAsistente.fromJson),
      acciones: lista('acciones', AccionAsistente.fromJson),
      sugerencias: (json['sugerencias'] as List? ?? const []).whereType<String>().toList(),
    );
  }

  /// Nombre legible de la intención para la etiqueta bajo la burbuja.
  String get etiquetaIntencion => switch (intencion) {
    'saludo' => 'Saludo',
    'agradecimiento' => 'Cortesía',
    'rastreo_folio' => 'Rastreo de folio',
    'pregunta_empaque' => 'Empaque del pedido',
    'recomendar_empaque' => 'Recomendador',
    'buscar_producto' => 'Catálogo',
    'informacion' => 'Información',
    'fuera_dominio' => 'Fuera de tema',
    'no_entendido' => 'Sin entender',
    _ => intencion,
  };
}

/// Lo esencial de un pedido para la tarjeta dentro del chat.
class PedidoResumen {
  final String folio;
  final String estado;
  final String? empaque;
  final String? platillo;
  final int cantidad;
  final int? minutos;
  final double? distanciaKm;
  final String? llegaEntre;
  final String? destino;
  final bool corregidoPorReglas;

  const PedidoResumen({
    required this.folio,
    required this.estado,
    this.empaque,
    this.platillo,
    this.cantidad = 1,
    this.minutos,
    this.distanciaKm,
    this.llegaEntre,
    this.destino,
    this.corregidoPorReglas = false,
  });

  factory PedidoResumen.fromJson(Map<String, dynamic> json) => PedidoResumen(
    folio: json['folio'] as String,
    estado: json['estado'] as String,
    empaque: json['empaque'] as String?,
    platillo: json['platillo'] as String?,
    cantidad: (json['cantidad'] as num?)?.toInt() ?? 1,
    minutos: (json['minutos'] as num?)?.toInt(),
    distanciaKm: (json['distancia_km'] as num?)?.toDouble(),
    llegaEntre: json['llega_entre'] as String?,
    destino: json['destino'] as String?,
    corregidoPorReglas: (json['corregido_por_reglas'] as bool?) ?? false,
  );
}

class FuenteAsistente {
  final String documento;
  final String titulo;

  const FuenteAsistente({required this.documento, required this.titulo});

  factory FuenteAsistente.fromJson(Map<String, dynamic> json) => FuenteAsistente(
    documento: (json['documento'] as String?) ?? '',
    titulo: (json['titulo'] as String?) ?? '',
  );
}

/// Acción que la app puede ejecutar: ver_folio, abrir_pedidos,
/// pedir_platillo (con platillo_id) o ver_catalogo.
class AccionAsistente {
  final String tipo;
  final String etiqueta;
  final String? folio;
  final int? platilloId;

  const AccionAsistente({required this.tipo, required this.etiqueta, this.folio, this.platilloId});

  factory AccionAsistente.fromJson(Map<String, dynamic> json) => AccionAsistente(
    tipo: (json['tipo'] as String?) ?? '',
    etiqueta: (json['etiqueta'] as String?) ?? '',
    folio: json['folio'] as String?,
    platilloId: (json['platillo_id'] as num?)?.toInt(),
  );
}

/// Un mensaje en la conversación (del comprador o del asistente).
class MensajeChat {
  final bool delComprador;
  final String texto;
  final RespuestaAsistente? respuesta;

  /// Si la petición falló: el mensaje original para reintentar.
  final String? reintentar;

  const MensajeChat.comprador(this.texto) : delComprador = true, respuesta = null, reintentar = null;

  MensajeChat.asistente(RespuestaAsistente r)
    : delComprador = false,
      texto = r.respuesta,
      respuesta = r,
      reintentar = null;

  const MensajeChat.error(this.texto, {required String this.reintentar}) : delComprador = false, respuesta = null;

  bool get esError => reintentar != null;
}
