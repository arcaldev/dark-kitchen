import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/pedido.dart';
import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/tarjeta_pedido.dart';
import '../../widgets/ui.dart';
import '../detalle_pedido_screen.dart';

/// Pestaña central del cliente: consulta por folio y listado con filtro de estado.
class MisOrdenesScreen extends StatefulWidget {
  const MisOrdenesScreen({super.key});

  @override
  State<MisOrdenesScreen> createState() => _MisOrdenesScreenState();
}

class _MisOrdenesScreenState extends State<MisOrdenesScreen> {
  final _folio = TextEditingController();
  late Future<List<Pedido>> _pedidos;
  String? _estado;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _folio.dispose();
    super.dispose();
  }

  void _cargar() => setState(() => _pedidos = context.read<ApiService>().obtenerPedidos());

  Future<void> _abrir(String folio) async {
    if (folio.trim().isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DetallePedidoScreen(folio: folio.trim().toUpperCase())),
    );
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: TextField(
            controller: _folio,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            onSubmitted: _abrir,
            decoration: InputDecoration(
              hintText: 'Buscar por folio',
              counterText: '',
              prefixIcon: const Icon(Icons.confirmation_number_outlined),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded, color: Paleta.oscuro),
                onPressed: () => _abrir(_folio.text),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 68,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            children: [
              for (final (valor, texto) in const [
                (null, 'Todas'),
                (Pedido.pendiente, 'Pendientes'),
                (Pedido.enviado, 'Enviadas'),
              ]) ...[
                Pildora(texto: texto, seleccionada: _estado == valor, alTocar: () => setState(() => _estado = valor)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Pedido>>(
            future: _pedidos,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const VistaCargando(texto: 'Cargando pedidos…');
              }
              if (snapshot.hasError) {
                return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
              }
              final pedidos = snapshot.data!.where((p) => _estado == null || p.estado == _estado).toList();
              if (pedidos.isEmpty) {
                return const VistaVacia(
                  icono: Icons.receipt_long_rounded,
                  titulo: 'Sin pedidos',
                  mensaje: 'Cuando pidas algo del catálogo aparecerá aquí.',
                );
              }
              return RefreshIndicator(
                color: Paleta.oscuro,
                onRefresh: () async => _cargar(),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  itemCount: pedidos.length,
                  itemBuilder: (context, i) => TarjetaPedido(
                    pedido: pedidos[i],
                    alTocar: () => _abrir(pedidos[i].folio),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
