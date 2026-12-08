import 'package:material_ui/material_ui.dart';

import '../models/recomendacion.dart';
import '../tema/tema.dart';

/// Pasos del recomendador como línea de tiempo con puntos grises.
class ListaProceso extends StatelessWidget {
  final List<PasoProceso> pasos;

  const ListaProceso({super.key, required this.pasos});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < pasos.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Paleta.relleno, shape: BoxShape.circle),
                      child: Text(
                        '${pasos[i].paso}',
                        style: const TextStyle(
                          color: Paleta.oscuro,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (i < pasos.length - 1)
                      Expanded(child: Container(width: 2, color: Paleta.relleno)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16, top: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pasos[i].titulo,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Paleta.oscuro),
                        ),
                        if (pasos[i].detalle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(pasos[i].detalle, style: const TextStyle(color: Paleta.gris, fontSize: 13)),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
