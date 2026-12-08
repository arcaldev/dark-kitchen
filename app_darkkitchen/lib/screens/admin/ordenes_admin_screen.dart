import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/pedido.dart';
import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/tarjeta_pedido.dart';
import '../detalle_pedido_screen.dart';
import 'enviar_pedido_screen.dart';

/// Pestaña 1 del administrador: resumen y órdenes con los pendientes primero.
class OrdenesAdminScreen extends StatefulWidget {
  const OrdenesAdminScreen({super.key});

  @override
  State<OrdenesAdminScreen> createState() => _OrdenesAdminScreenState();
}

class _OrdenesAdminScreenState extends State<OrdenesAdminScreen> {
  late Future<List<Pedido>> _pedidos;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    setState(() {
      _pedidos = context.read<ApiService>().obtenerPedidos().then(pendientesPrimero);
    });
  }

  Future<void> _ir(Widget pantalla) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Pedido>>(
      future: _pedidos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const VistaCargando(texto: 'Cargando pedidos…');
        }
        if (snapshot.hasError) {
          return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
        }
        final pedidos = snapshot.data!;
        if (pedidos.isEmpty) {
          return const VistaVacia(
            icono: Icons.space_dashboard_rounded,
            titulo: 'Sin pedidos',
            mensaje: 'Los pedidos de los clientes aparecerán aquí.',
          );
        }
        final pendientes = pedidos.where((p) => p.estaPendiente).length;
        return RefreshIndicator(
          color: Paleta.oscuro,
          onRefresh: () async => _cargar(),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            itemCount: pedidos.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      _Indicador(valor: pendientes, texto: 'Pendientes'),
                      const SizedBox(width: 32),
                      _Indicador(valor: pedidos.length - pendientes, texto: 'Enviados'),
                    ],
                  ),
                );
              }
              final pedido = pedidos[i - 1];
              return TarjetaPedido(
                pedido: pedido,
                alTocar: () => _ir(DetallePedidoScreen(folio: pedido.folio)),
                accion: pedido.estaPendiente
                    ? SizedBox(
                        height: 48,
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => _ir(EnviarPedidoScreen(pedido: pedido)),
                          style: FilledButton.styleFrom(
                            backgroundColor: Paleta.acentoOscuro,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radios.chico)),
                          ),
                          child: const Text('Ver recomendación', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      )
                    : null,
              );
            },
          ),
        );
      },
    );
  }
}

class _Indicador extends StatelessWidget {
  final int valor;
  final String texto;

  const _Indicador({required this.valor, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$valor', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Paleta.oscuro)),
        Text(texto, style: const TextStyle(color: Paleta.gris, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// Pendientes primero. El backend ya manda los más recientes primero y ese
/// orden se conserva dentro de cada grupo.
List<Pedido> pendientesPrimero(List<Pedido> pedidos) => [
      ...pedidos.where((p) => p.estaPendiente),
      ...pedidos.where((p) => !p.estaPendiente),
    ];
