import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/cocina.dart';
import '../models/pedido.dart';
import '../providers/modo_provider.dart';
import '../services/api_service.dart';
import '../services/ubicacion_service.dart';
import '../tema/tema.dart';
import '../widgets/chip_empaque.dart';
import '../widgets/estado_vista.dart';
import '../widgets/estilo_platillo.dart';
import '../widgets/mapa.dart';
import '../widgets/tarjeta_pedido.dart';
import '../widgets/tarjeta_ventana.dart';
import '../widgets/ui.dart';
import '../widgets/vista_recomendacion.dart';
import 'admin/enviar_pedido_screen.dart';

/// Seguimiento por folio (`GET /empaques/api/pedidos/<folio>/`).
///
/// La comparten ambos modos y cambia según el ModoProvider:
/// - cliente: pendiente → «Esperando a la cocina»; enviado → ventana de
///   entrega, trayecto y empaque como filas del mismo resumen;
/// - administrador: pendiente → botón «Recomendar y enviar»;
///   enviado → recomendación completa en solo lectura.
class DetallePedidoScreen extends StatefulWidget {
  final String folio;

  const DetallePedidoScreen({super.key, required this.folio});

  @override
  State<DetallePedidoScreen> createState() => _DetallePedidoScreenState();
}

class _DetallePedidoScreenState extends State<DetallePedidoScreen> {
  late Future<(Pedido, Cocina?)> _datos;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    final api = context.read<ApiService>();
    setState(() {
      _datos = () async {
        final pedido = await api.obtenerPedido(widget.folio);
        Cocina? cocina;
        try {
          cocina = await api.obtenerCocina();
        } on ApiException {
          cocina = null; // el mapa es opcional
        }
        return (pedido, cocina);
      }();
    });
  }

  Future<void> _recomendar(Pedido pedido) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EnviarPedidoScreen(pedido: pedido)),
    );
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final esAdmin = context.watch<ModoProvider>().esAdministrador;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Encabezado(titulo: 'Pedido #${widget.folio}'),
            Expanded(
              child: FutureBuilder<(Pedido, Cocina?)>(
                future: _datos,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const VistaCargando(texto: 'Consultando folio…');
                  }
                  if (snapshot.hasError) {
                    return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
                  }
                  final (pedido, cocina) = snapshot.data!;
                  final r = pedido.recomendacion;
                  return RefreshIndicator(
                    color: Paleta.oscuro,
                    onRefresh: () async => _cargar(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        if (cocina != null && pedido.tieneUbicacion) ...[
                          MapaTrayecto(
                            cocina: LatLng(cocina.latitud, cocina.longitud),
                            destino: LatLng(pedido.latitud!, pedido.longitud!),
                          ),
                          const SizedBox(height: 8),
                        ],
                        _Resumen(pedido: pedido, esAdmin: esAdmin),
                        if (pedido.estaPendiente && esAdmin) ...[
                          const SizedBox(height: 20),
                          BotonPrincipal(texto: 'Ver recomendación', alTocar: () => _recomendar(pedido)),
                        ] else if (r != null && esAdmin) ...[
                          const SizedBox(height: 12),
                          const Divider(),
                          const SizedBox(height: 20),
                          VistaRecomendacion(recomendacion: r),
                        ],
                      ],
                    ),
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

/// Resumen del pedido como lista: el platillo arriba y, debajo, una fila por
/// dato (estado, ventana de entrega, trayecto, empaque, dirección, cliente, fecha).
class _Resumen extends StatelessWidget {
  final Pedido pedido;
  final bool esAdmin;

  const _Resumen({required this.pedido, required this.esAdmin});

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final platillo = p.platillo;
    final r = p.recomendacion;
    final plan = r?.plan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              AvatarPlatillo(id: platillo?.id, tamano: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      platillo?.nombre ?? 'Pedido',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Paleta.oscuro),
                    ),
                    Text(
                      '${p.cantidad} pza · \$${p.totalMxn.toStringAsFixed(2)}',
                      style: const TextStyle(color: Paleta.gris),
                    ),
                  ],
                ),
              ),
              PildoraEstado(estado: p.estado),
            ],
          ),
        ),
        const Divider(),
        const SizedBox(height: 6),
        if (p.estaPendiente)
          const FilaDato(
            icono: Icons.hourglass_empty_rounded,
            texto: 'Esperando a la cocina',
            detalle: 'La hora de entrega y el empaque se asignan al aceptarlo.',
          )
        else if (!esAdmin && plan != null)
          FilasVentana(plan: plan),
        if (!esAdmin && r != null)
          FilaDato(
            icono: Icons.inventory_2_outlined,
            texto: EstiloEmpaque.de(r.empaque).nombre,
            detalle: 'Empaque',
          ),
        if (p.direccionEnvio.isNotEmpty)
          FilaDato(
            icono: Icons.location_on_outlined,
            texto: p.direccionCompleta,
            detalle: p.distanciaKm == null ? null : '${textoDistancia(p.distanciaKm!)} de la cocina',
          ),
        if (p.nombreCliente.isNotEmpty) FilaDato(icono: Icons.person_outline_rounded, texto: p.nombreCliente),
        FilaDato(
          icono: Icons.event_outlined,
          texto: 'Pedido ${formatoFecha(p.creado)}',
          detalle: p.enviadoEn == null ? null : 'Enviado ${formatoFecha(p.enviadoEn)}',
        ),
      ],
    );
  }
}
