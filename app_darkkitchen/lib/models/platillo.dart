/// Platillo del catálogo, tal como lo manda GET /empaques/api/platillos/.
class Platillo {
  final int id;
  final String nombre;
  final String tipoPlatillo;
  final double pesoKg;
  final double tempServicioC;
  final double porcentajeLiquido;
  final bool esCrujiente;
  final bool esFrio;
  final int tiempoPreparacionMin;
  final double precioMxn;
  final bool disponible;
  final String descripcion;

  const Platillo({
    required this.id,
    required this.nombre,
    required this.tipoPlatillo,
    required this.pesoKg,
    required this.tempServicioC,
    required this.porcentajeLiquido,
    required this.esCrujiente,
    required this.esFrio,
    required this.tiempoPreparacionMin,
    required this.precioMxn,
    required this.disponible,
    required this.descripcion,
  });

  factory Platillo.fromJson(Map<String, dynamic> json) {
    return Platillo(
      id: json['id'] as int,
      nombre: json['nombre'] as String,
      tipoPlatillo: json['tipo_platillo'] as String,
      pesoKg: (json['peso_kg'] as num).toDouble(),
      tempServicioC: (json['temp_servicio_c'] as num).toDouble(),
      porcentajeLiquido: (json['porcentaje_liquido'] as num).toDouble(),
      esCrujiente: json['es_crujiente'] == 1 || json['es_crujiente'] == true,
      esFrio: json['es_frio'] == 1 || json['es_frio'] == true,
      tiempoPreparacionMin: json['tiempo_preparacion_min'] as int,
      precioMxn: (json['precio_mxn'] as num).toDouble(),
      disponible: json['disponible'] as bool? ?? true,
      descripcion: json['descripcion'] as String? ?? '',
    );
  }
}
