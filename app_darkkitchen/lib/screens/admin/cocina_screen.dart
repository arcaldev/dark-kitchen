import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/cocina.dart';
import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/chip_empaque.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/mapa.dart';
import '../../widgets/ui.dart';

/// Pestaña 3 del administrador («Detalles negocio»): la cocina (fija en el
/// ITM Morelia, de ahí salen todas las distancias) y la ficha de cada empaque.
class CocinaScreen extends StatefulWidget {
  const CocinaScreen({super.key});

  @override
  State<CocinaScreen> createState() => _CocinaScreenState();
}

class _CocinaScreenState extends State<CocinaScreen> {
  late Future<(Cocina, List<FichaEmpaque>)> _datos;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    final api = context.read<ApiService>();
    setState(() {
      _datos = (() async => (await api.obtenerCocina(), await api.obtenerEmpaques()))();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Cocina, List<FichaEmpaque>)>(
      future: _datos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const VistaCargando(texto: 'Cargando negocio…');
        }
        if (snapshot.hasError) {
          return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
        }
        final (cocina, empaques) = snapshot.data!;
        final punto = LatLng(cocina.latitud, cocina.longitud);

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radios.grande),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: punto,
                    initialZoom: 9.6, // muestra completo el radio de reparto
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    capaMosaicos(),
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: punto,
                          radius: cocina.radioRepartoKm * 1000,
                          useRadiusInMeter: true,
                          color: Paleta.acento.withValues(alpha: 0.08),
                          borderColor: Paleta.acento,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                    MarkerLayer(markers: [marcadorCocina(punto)]),
                    atribucionOsm(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilaDato(icono: Icons.storefront_outlined, texto: cocina.nombre, detalle: cocina.direccion),
            FilaDato(
              icono: Icons.radar_rounded,
              texto: 'Reparte hasta ${cocina.radioRepartoKm.toStringAsFixed(0)} km',
              detalle: 'Medidos en línea recta desde la cocina',
            ),
            const SizedBox(height: 20),
            const TituloSeccion('Empaques'),
            for (final ficha in empaques) _TarjetaEmpaque(ficha: ficha),
          ],
        );
      },
    );
  }
}

class _TarjetaEmpaque extends StatelessWidget {
  final FichaEmpaque ficha;

  const _TarjetaEmpaque({required this.ficha});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.borde))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    EstiloEmpaque.de(ficha.empaque).nombre,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Paleta.oscuro),
                  ),
                ),
                Text(
                  '\$${ficha.costoMxn.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Paleta.oscuro),
                ),
              ],
            ),
            if (ficha.descripcion.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(ficha.descripcion, style: const TextStyle(color: Paleta.texto, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Marcador('hasta ${ficha.distanciaMaxKm.toStringAsFixed(0)} km'),
                Marcador('${ficha.tiempoCalidadMin} min'),
                Marcador('${ficha.pesoKg.toStringAsFixed(0)} kg'),
                Marcador('${ficha.liquidoMax.toStringAsFixed(0)} % líquido'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
