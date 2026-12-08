import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/lugar.dart';
import 'api_service.dart';

/// Instituto Tecnológico de Morelia: la cocina y el punto de partida del mapa.
/// Solo se usa si el servidor no responde; el valor oficial viene de GET api/cocina/.
const puntoItm = LatLng(19.72176, -101.18532);

/// Fachada de geocodificación para las pantallas. No usa el GPS ni plugins de
/// plataforma: le pide al servidor (que consulta OpenStreetMap), así Android y
/// web se comportan igual.
class UbicacionService {
  final ApiService _api;

  const UbicacionService(this._api);

  /// Coordenadas de la dirección que escribió el cliente (cerca de la cocina).
  /// Lanza ApiException 404 si no existe y 503 si el mapa no respondió.
  Future<Lugar> buscar(String direccion, {String codigoPostal = ''}) {
    final texto = [direccion.trim(), codigoPostal.trim()].where((p) => p.isNotEmpty).join(', ');
    return _api.buscarDireccion(texto);
  }

  /// Calle y código postal del punto bajo el pin, o null si no se pudo.
  Future<Lugar?> direccionDe(LatLng punto) async {
    try {
      return await _api.direccionDe(punto.latitude, punto.longitude);
    } on ApiException {
      return null;
    }
  }
}

/// Distancia en línea recta (km). La misma fórmula que usa el servidor.
double distanciaKm(LatLng a, LatLng b) {
  const radioTierra = 6371.0;
  double rad(double grados) => grados * math.pi / 180;
  final dLat = rad(b.latitude - a.latitude);
  final dLng = rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * radioTierra * math.asin(math.sqrt(h));
}

/// «850 m» o «8.4 km».
String textoDistancia(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';
