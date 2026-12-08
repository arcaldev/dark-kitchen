import 'package:material_ui/material_ui.dart';

import '../models/recomendacion.dart';
import '../tema/tema.dart';
import 'chip_empaque.dart';
import 'lista_proceso.dart';
import 'tarjeta_ventana.dart';
import 'ui.dart';

/// Toda la información de una recomendación. La usan la pantalla Resultado,
/// el detalle de un pedido enviado y, como [vistaPrevia], la pantalla de
/// envío (antes de decidir; ahí el plan va con el empaque que se elija).
/// Va directo sobre el fondo: títulos, filas y líneas divisorias.
class VistaRecomendacion extends StatelessWidget {
  final Recomendacion recomendacion;
  final bool vistaPrevia;

  const VistaRecomendacion({super.key, required this.recomendacion, this.vistaPrevia = false});

  @override
  Widget build(BuildContext context) {
    final r = recomendacion;
    final fuera = {for (final d in r.descartados) d.empaque};
    final plan = r.plan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Encabezado(recomendacion: r, etiqueta: vistaPrevia ? 'Empaque recomendado' : 'Empaque'),
        if (r.cambiadoPorAdministrador) ...[
          const SizedBox(height: 12),
          Nota(
            icono: Icons.swap_horiz_rounded,
            texto: 'El sistema recomendó ${EstiloEmpaque.de(r.empaqueRecomendado).nombre}; '
                'el administrador eligió ${EstiloEmpaque.de(r.empaque).nombre}.',
          ),
        ],
        if (r.corregidoPorReglas) ...[
          const SizedBox(height: 12),
          Nota(
            icono: Icons.rule_rounded,
            texto: 'El modelo prefería ${EstiloEmpaque.de(r.preferidoPorModelo).nombre}: '
                '${r.descartados.isEmpty ? 'ningún empaque cumplía las reglas' : r.descartados.first.razon}.',
          ),
        ],
        if (plan != null && !vistaPrevia) ...[
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 6),
          FilasPlan(plan: plan),
        ],
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 20),
        const TituloSeccion('Ranking del modelo'),
        for (final opcion in r.ranking) _BarraRanking(opcion: opcion, descartada: fuera.contains(opcion.empaque)),
        if (r.descartados.isNotEmpty) ...[
          const SizedBox(height: 24),
          const TituloSeccion('Descartados por las reglas'),
          for (final d in r.descartados)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    EstiloEmpaque.de(d.empaque).nombre,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Paleta.gris,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  Text(d.razon, style: const TextStyle(color: Paleta.texto, fontSize: 13)),
                ],
              ),
            ),
        ],
        // Antes de enviar, el proceso va abierto: es la explicación con la que se decide.
        if (r.proceso.isNotEmpty && vistaPrevia) ...[
          const SizedBox(height: 24),
          const TituloSeccion('Proceso paso a paso'),
          ListaProceso(pasos: r.proceso),
        ] else if (r.proceso.isNotEmpty) ...[
          const SizedBox(height: 8),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              iconColor: Paleta.oscuro,
              collapsedIconColor: Paleta.gris,
              title: const Text(
                'Proceso paso a paso',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Paleta.oscuro),
              ),
              children: [ListaProceso(pasos: r.proceso)],
            ),
          ),
        ],
      ],
    );
  }
}

/// Plan de envío con un empaque: ventana, indicación, calidad y costo.
class FilasPlan extends StatelessWidget {
  final PlanEmpaque plan;

  const FilasPlan({super.key, required this.plan});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilasVentana(plan: plan),
        FilaDato(icono: Icons.checklist_rounded, texto: plan.indicacion, detalle: 'Indicación'),
        FilaDato(
          icono: Icons.thermostat_rounded,
          texto: '${plan.tiempoMaxCalidadMin} min',
          detalle: 'Calidad garantizada',
        ),
        FilaDato(
          icono: Icons.payments_outlined,
          texto: '\$${plan.costoEmpaqueMxn.toStringAsFixed(2)}',
          detalle: 'Costo del empaque',
        ),
      ],
    );
  }
}

/// Empaque elegido en grande y la confianza del modelo a la derecha.
class _Encabezado extends StatelessWidget {
  final Recomendacion recomendacion;
  final String etiqueta;

  const _Encabezado({required this.recomendacion, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    final r = recomendacion;
    // Confianza del empaque con el que sale (puede no ser el recomendado).
    final confianza = r.ranking
            .where((o) => o.empaque == r.empaque)
            .map((o) => o.confianza)
            .firstOrNull ??
        r.confianza;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta, style: const TextStyle(color: Paleta.gris, fontWeight: FontWeight.w600)),
              Text(
                EstiloEmpaque.de(r.empaque).nombre,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Paleta.oscuro),
              ),
              if (r.modeloNombre != null)
                Text(r.modeloNombre!, style: const TextStyle(color: Paleta.gris, fontSize: 12)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${(confianza * 100).round()}%',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Paleta.oscuro),
            ),
            const Text('confianza', style: TextStyle(color: Paleta.gris, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}

class _BarraRanking extends StatelessWidget {
  final OpcionRanking opcion;
  final bool descartada;

  const _BarraRanking({required this.opcion, required this.descartada});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 128,
            child: Text(
              EstiloEmpaque.de(opcion.empaque).nombre,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: descartada ? Paleta.gris : Paleta.oscuro,
                decoration: descartada ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: opcion.confianza,
                minHeight: 6,
                color: descartada ? Paleta.gris : Paleta.oscuro,
                backgroundColor: Paleta.relleno,
              ),
            ),
          ),
          SizedBox(
            width: 46,
            child: Text(
              '${(opcion.confianza * 100).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w700, color: Paleta.oscuro, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
