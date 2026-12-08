/// Dirección ubicada en el mapa: texto de la calle, código postal y
/// coordenadas. La regresan `api/direcciones/buscar/` (dirección escrita →
/// coordenadas) y `api/direcciones/inversa/` (coordenadas → calle).
class Lugar {
  final String calle;
  final String codigoPostal;
  final double latitud;
  final double longitud;

  const Lugar({
    required this.calle,
    required this.codigoPostal,
    required this.latitud,
    required this.longitud,
  });

  factory Lugar.fromJson(Map<String, dynamic> json) => Lugar(
        calle: json['calle'] as String? ?? '',
        codigoPostal: json['codigo_postal'] as String? ?? '',
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
      );
}
