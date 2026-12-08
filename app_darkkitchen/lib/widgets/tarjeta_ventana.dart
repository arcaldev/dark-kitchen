import 'package:material_ui/material_ui.dart';

import '../models/recomendacion.dart';
import '../services/ubicacion_service.dart';
import '../tema/tema.dart';
import 'ui.dart';

/// Ventana de entrega como filas de lista (mismo formato que el resumen del
/// pedido): hora de llegada en azul, salida de la cocina y trayecto.
class FilasVentana extends StatelessWidget {
  final PlanEmpaque plan;

  const FilasVentana({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    final v = plan.ventana;
    final trayecto = [
      if (plan.distanciaKm != null) textoDistancia(plan.distanciaKm!),
      '${plan.minutosTraslado} min de camino',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilaDato(
          icono: Icons.schedule_rounded,
          texto: 'Llega entre ${v.inicio} y ${v.fin}',
          colorTexto: Paleta.acento,
          detalle: 'Sale de la cocina a las ${v.horaListo}',
        ),
        FilaDato(icono: Icons.route_outlined, texto: trayecto),
        if (plan.advertencia != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Nota(texto: plan.advertencia!, icono: Icons.warning_amber_rounded),
          ),
      ],
    );
  }
}
