import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';

/// Capa de mosaicos de OpenStreetMap que comparten todos los mapas de la app.
TileLayer capaMosaicos() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'mx.cassyfood.app',
    );

/// Atribución obligatoria de OpenStreetMap, discreta en la esquina superior
/// derecha (abajo quedan los botones de cada mapa).
Widget atribucionOsm() => SimpleAttributionLayer(
      alignment: Alignment.topRight,
      backgroundColor: const Color(0xCCFFFFFF),
      builder: (_) => const Text('© OpenStreetMap', style: TextStyle(fontSize: 11)),
    );

/// Pin de la cocina: círculo oscuro con un gorro de chef.
class PinCocina extends StatelessWidget {
  const PinCocina({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Paleta.oscuro,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: sombraSuave,
      ),
      child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 20),
    );
  }
}

/// Pin de la entrega: gota azul (acento) con sombra.
class PinDestino extends StatelessWidget {
  final double tamano;

  const PinDestino({super.key, this.tamano = 44});

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.location_on_rounded,
      size: tamano,
      color: Paleta.acento,
      shadows: const [Shadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 3))],
    );
  }
}

Marker marcadorCocina(LatLng punto) =>
    Marker(point: punto, width: 42, height: 42, child: const PinCocina());

/// El pin se dibuja con la punta sobre el punto (por eso se sube medio alto).
Marker marcadorDestino(LatLng punto) => Marker(
      point: punto,
      width: 44,
      height: 44,
      alignment: Alignment.topCenter,
      child: const PinDestino(),
    );

/// Mapa fijo que encuadra la cocina y el destino, con la línea del trayecto.
class MapaTrayecto extends StatelessWidget {
  final LatLng cocina;
  final LatLng destino;
  final double alto;
  final double radio;

  const MapaTrayecto({
    super.key,
    required this.cocina,
    required this.destino,
    this.alto = 200,
    this.radio = Radios.medio,
  });

  @override
  Widget build(BuildContext context) {
    final mismoPunto = cocina.latitude == destino.latitude && cocina.longitude == destino.longitude;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: SizedBox(
        height: alto,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: destino,
            initialZoom: 14,
            initialCameraFit: mismoPunto
                ? null
                : CameraFit.coordinates(
                    coordinates: [cocina, destino],
                    padding: const EdgeInsets.fromLTRB(48, 64, 48, 32),
                    maxZoom: 16,
                  ),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag | InteractiveFlag.doubleTapZoom,
            ),
          ),
          children: [
            capaMosaicos(),
            PolylineLayer(
              polylines: [
                Polyline(
                  points: [cocina, destino],
                  strokeWidth: 4,
                  color: Paleta.oscuro.withValues(alpha: 0.7),
                  pattern: StrokePattern.dashed(segments: const [10, 8]),
                ),
              ],
            ),
            MarkerLayer(markers: [marcadorCocina(cocina), marcadorDestino(destino)]),
            atribucionOsm(),
          ],
        ),
      ),
    );
  }
}
