import 'package:material_ui/material_ui.dart';

import '../models/platillo.dart';
import '../tema/tema.dart';
import 'estilo_platillo.dart';

/// Elemento de la cuadrícula del catálogo: foto, nombre, precio y tipo.
/// Va directo sobre el fondo, sin tarjeta alrededor.
class TarjetaPlatillo extends StatelessWidget {
  final Platillo platillo;
  final VoidCallback alTocar;

  const TarjetaPlatillo({super.key, required this.platillo, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final p = platillo;
    return InkWell(
      borderRadius: BorderRadius.circular(Radios.medio),
      onTap: p.disponible ? alTocar : null,
      child: Opacity(
        opacity: p.disponible ? 1 : 0.45,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(tag: 'platillo-${p.id}', child: ImagenPlatillo(id: p.id)),
                  if (!p.disponible)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Paleta.oscuro, borderRadius: BorderRadius.circular(20)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          child: Text(
                            'Agotado',
                            style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              p.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Paleta.oscuro),
            ),
            const SizedBox(height: 2),
            Text(
              '\$${p.precioMxn.toStringAsFixed(0)} · ${p.tiempoPreparacionMin} min',
              style: const TextStyle(color: Paleta.gris, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
