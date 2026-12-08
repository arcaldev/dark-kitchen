import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/cocina.dart';
import '../../models/pedido.dart';
import '../../providers/modo_provider.dart';
import '../../services/ubicacion_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/estilo_platillo.dart';
import '../../widgets/mapa.dart';
import '../../widgets/ui.dart';

/// Pedido creado: folio, trayecto en el mapa y resumen en forma de lista.
class ConfirmacionScreen extends StatelessWidget {
  final Pedido pedido;
  final Cocina? cocina;

  const ConfirmacionScreen({super.key, required this.pedido, this.cocina});

  void _verPedidos(BuildContext context) {
    context.read<ModoProvider>().irA(1);
    Navigator.of(context).popUntil((ruta) => ruta.isFirst);
  }

  Future<void> _copiar(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: pedido.folio));
    if (context.mounted) mostrarMensaje(context, 'Folio copiado', icono: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final platillo = p.platillo;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.check_circle_rounded, color: Paleta.acento, size: 56),
            ),
            const SizedBox(height: 14),
            const Text(
              'Pedido recibido',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Paleta.oscuro),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  'Folio ${p.folio}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Paleta.texto, letterSpacing: 1),
                ),
                IconButton(
                  tooltip: 'Copiar folio',
                  icon: const Icon(Icons.copy_rounded, size: 18, color: Paleta.gris),
                  onPressed: () => _copiar(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (cocina != null && p.tieneUbicacion) ...[
              MapaTrayecto(
                cocina: LatLng(cocina!.latitud, cocina!.longitud),
                destino: LatLng(p.latitud!, p.longitud!),
                alto: 180,
              ),
              const SizedBox(height: 12),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  AvatarPlatillo(id: platillo?.id, tamano: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          platillo?.nombre ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Paleta.oscuro),
                        ),
                        Text('${p.cantidad} pza', style: const TextStyle(color: Paleta.gris)),
                      ],
                    ),
                  ),
                  Text(
                    '\$${p.totalMxn.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Paleta.oscuro),
                  ),
                ],
              ),
            ),
            const Divider(),
            FilaDato(
              icono: Icons.location_on_outlined,
              texto: p.direccionCompleta,
              detalle: p.distanciaKm == null ? null : '${textoDistancia(p.distanciaKm!)} de la cocina',
            ),
            if (p.nombreCliente.isNotEmpty) FilaDato(icono: Icons.person_outline_rounded, texto: p.nombreCliente),
            const SizedBox(height: 24),
            BotonPrincipal(texto: 'Ver mis pedidos', alTocar: () => _verPedidos(context)),
            const SizedBox(height: 6),
            Center(
              child: BotonTexto(
                texto: 'Seguir pidiendo',
                alTocar: () => Navigator.of(context).popUntil((ruta) => ruta.isFirst),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
