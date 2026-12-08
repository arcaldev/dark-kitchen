import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/pedido.dart';
import '../../models/recomendacion.dart';
import '../../services/api_service.dart';
import '../../services/ubicacion_service.dart';
import '../../tema/tema.dart';
import '../../widgets/chip_empaque.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/ui.dart';
import '../../widgets/vista_recomendacion.dart';

/// Pedido pendiente: al abrir ya muestra la recomendación completa (empaque,
/// ranking, descartados y proceso) con los datos que mandó el cliente, sin
/// enviarlo. Con eso a la vista el administrador elige el empaque (el
/// recomendado u otro que permitan las reglas) y envía el paquete. Al enviar
/// solo regresa con un aviso: la explicación ya se vio antes de decidir.
class EnviarPedidoScreen extends StatefulWidget {
  final Pedido pedido;

  const EnviarPedidoScreen({super.key, required this.pedido});

  @override
  State<EnviarPedidoScreen> createState() => _EnviarPedidoScreenState();
}

class _EnviarPedidoScreenState extends State<EnviarPedidoScreen> {
  late Future<Recomendacion> _recomendacion;
  String? _elegido;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    setState(() {
      _elegido = null;
      _recomendacion = context.read<ApiService>().recomendacionDePedido(widget.pedido.folio);
    });
  }

  Future<bool> _confirmar(String empaque) async {
    final respuesta = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('¿Enviar paquete?', style: TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
          '#${widget.pedido.folio} sale en ${EstiloEmpaque.de(empaque).nombre} y pasa a enviado.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          BotonTexto(texto: 'Cancelar', alTocar: () => Navigator.pop(dialogo, false)),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            style: FilledButton.styleFrom(backgroundColor: Paleta.acentoOscuro),
            child: const Text('Sí, enviar'),
          ),
        ],
      ),
    );
    return respuesta ?? false;
  }

  Future<void> _enviar(String empaque) async {
    if (!await _confirmar(empaque) || !mounted) return;
    setState(() => _enviando = true);
    try {
      final resultado = await context.read<ApiService>().enviarPedido(widget.pedido.folio, empaque);
      if (!mounted) return;
      mostrarMensaje(
        context,
        'Pedido #${resultado.folio ?? widget.pedido.folio} enviado en ${EstiloEmpaque.de(resultado.empaque).nombre}.',
        icono: Icons.local_shipping_outlined,
      );
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pedido = widget.pedido;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Encabezado(titulo: 'Pedido #${pedido.folio}'),
            Expanded(
              child: FutureBuilder<Recomendacion>(
                future: _recomendacion,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const VistaCargando(texto: 'Calculando empaque…');
                  }
                  if (snapshot.hasError) {
                    return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
                  }
                  final r = snapshot.data!;
                  final elegido = _elegido ?? r.empaque;
                  final opcion = r.opciones.where((o) => o.empaque == elegido).firstOrNull;
                  return Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          children: [
                            FilaDato(
                              icono: Icons.receipt_long_outlined,
                              texto: '${pedido.cantidad} × ${pedido.platillo?.nombre ?? ''}',
                              detalle: pedido.direccionEnvio,
                            ),
                            if (pedido.distanciaKm != null)
                              FilaDato(
                                icono: Icons.route_outlined,
                                texto: textoDistancia(pedido.distanciaKm!),
                                detalle: 'Distancia desde la cocina',
                              ),
                            const SizedBox(height: 8),
                            const Divider(),
                            const SizedBox(height: 20),
                            VistaRecomendacion(recomendacion: r, vistaPrevia: true),
                            const SizedBox(height: 4),
                            const Divider(),
                            const SizedBox(height: 20),
                            const TituloSeccion('Empaque para enviar'),
                            for (final o in r.opciones)
                              _OpcionEmpaque(
                                opcion: o,
                                elegida: o.empaque == elegido,
                                // El motivo de los descartados ya se explicó arriba.
                                explicada: r.descartados.any((d) => d.empaque == o.empaque),
                                alElegir: () => setState(() => _elegido = o.empaque),
                              ),
                            if (opcion?.plan != null) ...[
                              const SizedBox(height: 12),
                              const Divider(),
                              const SizedBox(height: 20),
                              TituloSeccion('Envío en ${EstiloEmpaque.de(elegido).nombre}'),
                              FilasPlan(plan: opcion!.plan!),
                            ],
                          ],
                        ),
                      ),
                      DecoratedBox(
                        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Paleta.borde))),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                          child: BotonPrincipal(
                            texto: 'Enviar paquete',
                            icono: Icons.local_shipping_outlined,
                            cargando: _enviando,
                            alTocar: () => _enviar(elegido),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un empaque para elegir: nombre, confianza del modelo y, si las reglas no
/// lo permiten, el motivo (y no se puede tocar).
class _OpcionEmpaque extends StatelessWidget {
  final OpcionEnvio opcion;
  final bool elegida;
  final bool explicada;
  final VoidCallback alElegir;

  const _OpcionEmpaque({
    required this.opcion,
    required this.elegida,
    required this.explicada,
    required this.alElegir,
  });

  @override
  Widget build(BuildContext context) {
    final o = opcion;
    final porcentaje = '${(o.confianza * 100).round()} %';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: elegida ? Paleta.acentoSuave : Colors.transparent,
        borderRadius: BorderRadius.circular(Radios.medio),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radios.medio),
          onTap: o.posible ? alElegir : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    !o.posible
                        ? Icons.block_rounded
                        : elegida
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color: !o.posible ? Paleta.borde : (elegida ? Paleta.acento : Paleta.gris),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        EstiloEmpaque.de(o.empaque).nombre,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: o.posible ? Paleta.oscuro : Paleta.gris,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        o.posible
                            ? 'Confianza del modelo: $porcentaje'
                            : explicada
                                ? 'Descartado por las reglas'
                                : o.razon ?? 'Descartado por las reglas',
                        style: const TextStyle(color: Paleta.gris, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (o.recomendado) ...[const SizedBox(width: 8), const Marcador('Recomendado')],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
