/// Resultado del recomendador de empaques.
///
/// Se arma desde dos JSON del backend:
/// - la respuesta de `POST recomendar/`, `GET pedidos/<folio>/recomendacion/` y
///   `POST pedidos/<folio>/enviar/` (traen además proceso y modelo);
/// - el objeto "recomendacion" de `GET /empaques/api/pedidos/<folio>/` (lo guardado).
///
/// [empaque] es con el que se envía; [empaqueRecomendado] lo que propuso el
/// sistema. Solo difieren si el administrador eligió otro.
class Recomendacion {
  final String empaque;
  final String empaqueRecomendado;
  final String preferidoPorModelo;
  final double confianza;
  final bool corregidoPorReglas;
  final String motivo;
  final List<OpcionRanking> ranking;
  final List<Descartado> descartados;
  final PlanEmpaque? plan;
  final List<PasoProceso> proceso;
  final String? modeloNombre;
  final String? folio;
  final String? estado;
  final DateTime? enviadoEn;

  /// Solo en la vista previa de un pedido: los 4 empaques con su plan.
  final List<OpcionEnvio> opciones;

  const Recomendacion({
    required this.empaque,
    required this.empaqueRecomendado,
    required this.preferidoPorModelo,
    required this.confianza,
    required this.corregidoPorReglas,
    required this.motivo,
    required this.ranking,
    required this.descartados,
    required this.plan,
    this.proceso = const [],
    this.modeloNombre,
    this.folio,
    this.estado,
    this.enviadoEn,
    this.opciones = const [],
  });

  bool get cambiadoPorAdministrador => empaque != empaqueRecomendado;

  factory Recomendacion.fromJson(Map<String, dynamic> json) {
    List<T> lista<T>(String clave, T Function(Map<String, dynamic>) crear) {
      final valor = json[clave] as List<dynamic>? ?? const [];
      return valor.map((e) => crear(e as Map<String, dynamic>)).toList();
    }

    final enviado = json['enviado_en'] as String?;
    final empaque = json['empaque'] as String;
    return Recomendacion(
      empaque: empaque,
      empaqueRecomendado: json['empaque_recomendado'] as String? ?? empaque,
      preferidoPorModelo: json['preferido_por_modelo'] as String? ?? '',
      confianza: (json['confianza'] as num? ?? 0).toDouble(),
      corregidoPorReglas: json['corregido_por_reglas'] as bool? ?? false,
      motivo: json['motivo'] as String? ?? '',
      ranking: lista('ranking', OpcionRanking.fromJson),
      descartados: lista('descartados', Descartado.fromJson),
      plan: json['plan'] == null
          ? null
          : PlanEmpaque.fromJson(json['plan'] as Map<String, dynamic>),
      proceso: lista('proceso', PasoProceso.fromJson),
      modeloNombre: json['modelo_nombre'] as String?,
      folio: json['folio'] as String?,
      estado: json['estado'] as String?,
      enviadoEn: enviado == null ? null : DateTime.parse(enviado).toLocal(),
      opciones: lista('opciones', OpcionEnvio.fromJson),
    );
  }
}

/// Un empaque posible para enviar un pedido: confianza del modelo, si las
/// reglas lo permiten (y si no, por qué) y el plan que tendría el envío.
class OpcionEnvio {
  final String empaque;
  final double confianza;
  final bool recomendado;
  final bool posible;
  final String? razon;
  final PlanEmpaque? plan;

  const OpcionEnvio({
    required this.empaque,
    required this.confianza,
    required this.recomendado,
    required this.posible,
    this.razon,
    this.plan,
  });

  factory OpcionEnvio.fromJson(Map<String, dynamic> json) => OpcionEnvio(
        empaque: json['empaque'] as String,
        confianza: (json['confianza'] as num? ?? 0).toDouble(),
        recomendado: json['recomendado'] as bool? ?? false,
        posible: json['posible'] as bool? ?? false,
        razon: json['razon'] as String?,
        plan: json['plan'] == null ? null : PlanEmpaque.fromJson(json['plan'] as Map<String, dynamic>),
      );
}

class OpcionRanking {
  final String empaque;
  final double confianza;

  const OpcionRanking(this.empaque, this.confianza);

  factory OpcionRanking.fromJson(Map<String, dynamic> json) =>
      OpcionRanking(json['empaque'] as String, (json['confianza'] as num).toDouble());
}

class Descartado {
  final String empaque;
  final double confianza;
  final String razon;

  const Descartado(this.empaque, this.confianza, this.razon);

  factory Descartado.fromJson(Map<String, dynamic> json) => Descartado(
        json['empaque'] as String,
        (json['confianza'] as num).toDouble(),
        json['razon'] as String? ?? '',
      );
}

class PasoProceso {
  final int paso;
  final String titulo;
  final String detalle;

  const PasoProceso(this.paso, this.titulo, this.detalle);

  factory PasoProceso.fromJson(Map<String, dynamic> json) => PasoProceso(
        json['paso'] as int,
        json['titulo'] as String,
        json['detalle'] as String? ?? '',
      );
}

class VentanaEntrega {
  final String horaListo;
  final String inicio;
  final String fin;
  final int margenMin;
  final String texto;

  const VentanaEntrega({
    required this.horaListo,
    required this.inicio,
    required this.fin,
    required this.margenMin,
    required this.texto,
  });

  factory VentanaEntrega.fromJson(Map<String, dynamic> json) => VentanaEntrega(
        horaListo: json['hora_listo'] as String,
        inicio: json['inicio'] as String,
        fin: json['fin'] as String,
        margenMin: json['margen_min'] as int,
        texto: json['texto'] as String,
      );
}

class PlanEmpaque {
  final String empaque;
  final String nombre;
  final double? distanciaKm;
  final int minutosTraslado;
  final double costoEmpaqueMxn;
  final String indicacion;
  final int tiempoMaxCalidadMin;
  final VentanaEntrega ventana;
  final String? advertencia;

  const PlanEmpaque({
    required this.empaque,
    required this.nombre,
    this.distanciaKm,
    required this.minutosTraslado,
    required this.costoEmpaqueMxn,
    required this.indicacion,
    required this.tiempoMaxCalidadMin,
    required this.ventana,
    this.advertencia,
  });

  factory PlanEmpaque.fromJson(Map<String, dynamic> json) => PlanEmpaque(
        empaque: json['empaque'] as String,
        nombre: json['nombre'] as String? ?? json['empaque'] as String,
        distanciaKm: (json['distancia_km'] as num?)?.toDouble(),
        minutosTraslado: json['minutos_traslado'] as int,
        costoEmpaqueMxn: (json['costo_empaque_mxn'] as num).toDouble(),
        indicacion: json['indicacion'] as String,
        tiempoMaxCalidadMin: json['tiempo_max_calidad_min'] as int,
        ventana: VentanaEntrega.fromJson(json['ventana'] as Map<String, dynamic>),
        advertencia: json['advertencia'] as String?,
      );
}
