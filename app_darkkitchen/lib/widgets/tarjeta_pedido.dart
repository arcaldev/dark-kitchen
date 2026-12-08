import 'package:material_ui/material_ui.dart';

import '../models/pedido.dart';
import '../services/ubicacion_service.dart';
import '../tema/tema.dart';
import 'chip_empaque.dart';
import 'estilo_platillo.dart';

/// Estado del pedido como marcador de texto (mismo color que los empaques).
class PildoraEstado extends StatelessWidget {
  final String estado;

  const PildoraEstado({super.key, required this.estado});

  @override
  Widget build(BuildContext context) => Marcador(switch (estado) {
        Pedido.pendiente => 'Pendiente',
        Pedido.enviado => 'Enviado',
        _ => estado,
      });
}

/// Fila de pedido, directo sobre el fondo y separada por una línea:
/// foto del platillo, nombre, folio, total, distancia, estado y empaque.
class TarjetaPedido extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback? alTocar;
  final Widget? accion;

  const TarjetaPedido({super.key, required this.pedido, this.alTocar, this.accion});

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final platillo = p.platillo;
    final empaque = p.recomendacion?.empaque;
    final detalle = [
      '\$${p.totalMxn.toStringAsFixed(2)}',
      '${p.cantidad} pza',
      if (p.distanciaKm != null) textoDistancia(p.distanciaKm!),
    ].join(' · ');

    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.borde))),
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Row(
                children: [
                  AvatarPlatillo(id: platillo?.id, tamano: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          platillo?.nombre ?? 'Pedido',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Paleta.oscuro),
                        ),
                        const SizedBox(height: 2),
                        Text('#${p.folio}', style: const TextStyle(color: Paleta.gris, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(detalle, style: const TextStyle(color: Paleta.texto, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      PildoraEstado(estado: p.estado),
                      if (empaque != null) ...[const SizedBox(height: 6), ChipEmpaque(empaque: empaque)],
                    ],
                  ),
                ],
              ),
              if (accion != null) ...[const SizedBox(height: 12), accion!],
            ],
          ),
        ),
      ),
    );
  }
}
