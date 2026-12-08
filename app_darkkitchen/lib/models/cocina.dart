/// Ubicación de la cocina (GET /empaques/api/cocina/): punto de partida del reparto.
class Cocina {
  final String nombre;
  final String direccion;
  final double latitud;
  final double longitud;
  final double radioRepartoKm;

  const Cocina({
    required this.nombre,
    required this.direccion,
    required this.latitud,
    required this.longitud,
    required this.radioRepartoKm,
  });

  factory Cocina.fromJson(Map<String, dynamic> json) => Cocina(
        nombre: json['nombre'] as String? ?? 'CassyFood',
        direccion: json['direccion'] as String? ?? '',
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
        radioRepartoKm: (json['radio_reparto_km'] as num? ?? 15).toDouble(),
      );
}

/// Ficha de un empaque (GET /empaques/api/empaques/): texto y límites de las reglas.
class FichaEmpaque {
  final String empaque;
  final String nombre;
  final String descripcion;
  final double costoMxn;
  final int margenMin;
  final double distanciaMaxKm;
  final int tiempoCalidadMin;
  final double pesoKg;
  final double liquidoMax;

  const FichaEmpaque({
    required this.empaque,
    required this.nombre,
    required this.descripcion,
    required this.costoMxn,
    required this.margenMin,
    required this.distanciaMaxKm,
    required this.tiempoCalidadMin,
    required this.pesoKg,
    required this.liquidoMax,
  });

  factory FichaEmpaque.fromJson(Map<String, dynamic> json) => FichaEmpaque(
        empaque: json['empaque'] as String,
        nombre: json['nombre'] as String? ?? json['empaque'] as String,
        descripcion: json['descripcion'] as String? ?? '',
        costoMxn: (json['costo_empaque_mxn'] as num? ?? 0).toDouble(),
        margenMin: json['margen_min'] as int? ?? 0,
        distanciaMaxKm: (json['distancia_max_km'] as num? ?? 0).toDouble(),
        tiempoCalidadMin: json['tiempo_calidad_min'] as int? ?? 0,
        pesoKg: (json['peso_kg'] as num? ?? 0).toDouble(),
        liquidoMax: (json['liquido_max'] as num? ?? 0).toDouble(),
      );
}
