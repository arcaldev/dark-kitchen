import 'package:material_ui/material_ui.dart';

import '../../models/pedido.dart';
import '../../models/recomendacion.dart';
import '../../tema/tema.dart';
import '../../widgets/ui.dart';
import '../../widgets/vista_recomendacion.dart';

/// Resultado de POST /empaques/api/recomendar/.
class ResultadoScreen extends StatelessWidget {
  final Recomendacion recomendacion;

  const ResultadoScreen({super.key, required this.recomendacion});

  @override
  Widget build(BuildContext context) {
    final r = recomendacion;
    final enviado = r.estado == Pedido.enviado;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Encabezado(titulo: 'Recomendación'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (enviado) ...[
                    Nota(
                      icono: Icons.check_circle_rounded,
                      color: Paleta.acento,
                      texto: 'Pedido #${r.folio} enviado.',
                    ),
                    const SizedBox(height: 20),
                  ],
                  VistaRecomendacion(recomendacion: r),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: BotonPrincipal(texto: 'Listo', alTocar: () => Navigator.of(context).pop()),
            ),
          ],
        ),
      ),
    );
  }
}
