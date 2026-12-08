import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/cocina.dart';
import '../../models/lugar.dart';
import '../../models/platillo.dart';
import '../../services/api_service.dart';
import '../../services/ubicacion_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/mapa.dart';
import '../../widgets/ui.dart';
import 'confirmacion_screen.dart';

/// Dirección de entrega. El mapa arranca en la cocina (ITM Morelia) y la
/// dirección se puede dar de dos formas, siempre sincronizadas:
/// - escribiéndola: se busca en el mapa y el pin salta a ese punto;
/// - moviendo el mapa: el pin fijo marca el punto y se llena la calle.
/// Al confirmar, si el texto cambió desde la última búsqueda se vuelve a
/// ubicar, así el pedido siempre lleva las coordenadas de lo escrito.
class DireccionScreen extends StatefulWidget {
  final Platillo platillo;
  final int cantidad;

  const DireccionScreen({super.key, required this.platillo, required this.cantidad});

  @override
  State<DireccionScreen> createState() => _DireccionScreenState();
}

class _DireccionScreenState extends State<DireccionScreen> {
  final _form = GlobalKey<FormState>();
  final _mapa = MapController();
  final _nombre = TextEditingController();
  final _direccion = TextEditingController();
  final _codigoPostal = TextEditingController();

  Cocina? _cocina;
  LatLng? _centro;
  String? _errorCocina;

  /// Texto (calle + CP) que corresponde al punto actual del pin. Si el texto
  /// de los campos es distinto, hay que volver a ubicarlo antes de pedir.
  String _textoUbicado = '';
  String? _errorDireccion;
  String? _ubicadaComo;
  bool _buscando = false;
  bool _enviando = false;
  Timer? _esperaEscritura;
  Timer? _esperaMapa;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _esperaEscritura?.cancel();
    _esperaMapa?.cancel();
    _mapa.dispose();
    for (final c in [_nombre, _direccion, _codigoPostal]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _textoActual => '${_direccion.text.trim()}|${_codigoPostal.text.trim()}';
  bool get _textoPendiente => _direccion.text.trim().isNotEmpty && _textoActual != _textoUbicado;

  /// Lee la cocina del servidor y centra el mapa ahí.
  Future<void> _iniciar() async {
    Cocina? cocina;
    try {
      cocina = await context.read<ApiService>().obtenerCocina();
    } on ApiException catch (e) {
      _errorCocina = e.mensaje;
    }
    if (!mounted) return;
    setState(() {
      _cocina = cocina;
      _centro = cocina == null ? puntoItm : LatLng(cocina.latitud, cocina.longitud);
    });
  }

  /// Regresa el mapa a la cocina.
  void _volverALaCocina() {
    final cocina = _cocina;
    _mapa.move(cocina == null ? puntoItm : LatLng(cocina.latitud, cocina.longitud), 16);
  }

  // ------------------------------------------------------------ texto → mapa

  void _alEscribir() {
    setState(() {
      _errorDireccion = null;
      _ubicadaComo = null;
    });
    _esperaEscritura?.cancel();
    if (_direccion.text.trim().length < 4) return;
    _esperaEscritura = Timer(const Duration(milliseconds: 900), _ubicarTexto);
  }

  /// Busca en el mapa lo escrito y mueve el pin ahí. Regresa true si quedó
  /// ubicada (o si el mapa no respondió y se conserva el pin actual).
  Future<bool> _ubicarTexto() async {
    _esperaEscritura?.cancel();
    final texto = _textoActual;
    if (_direccion.text.trim().isEmpty) return false;
    setState(() => _buscando = true);
    try {
      final lugar = await context.read<UbicacionService>().buscar(
            _direccion.text,
            codigoPostal: _codigoPostal.text,
          );
      if (!mounted || texto != _textoActual) return false; // el cliente siguió escribiendo
      final punto = LatLng(lugar.latitud, lugar.longitud);
      _mapa.move(punto, 17);
      setState(() {
        _centro = punto;
        _ubicadaComo = lugar.calle;
        if (_codigoPostal.text.trim().isEmpty && lugar.codigoPostal.isNotEmpty) {
          _codigoPostal.text = lugar.codigoPostal;
        }
        _textoUbicado = _textoActual;
      });
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      if (e.status == 404) {
        setState(() => _errorDireccion = 'No encontramos esta dirección. Revísala o mueve el mapa.');
        return false;
      }
      // Sin servicio de mapas: se respeta el punto que el cliente marcó.
      setState(() => _textoUbicado = _textoActual);
      mostrarError(context, '${e.mensaje}. Se usará el punto marcado en el mapa.');
      return true;
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  // ------------------------------------------------------------ mapa → texto

  void _alMoverMapa(MapEvent evento) {
    // Los movimientos que hace la búsqueda (controlador) no reescriben el texto.
    if (evento.source == MapEventSource.mapController) return;
    final termino = evento is MapEventMoveEnd ||
        evento is MapEventFlingAnimationEnd ||
        evento is MapEventDoubleTapZoomEnd ||
        evento is MapEventScrollWheelZoom;
    if (!termino) return;
    _esperaMapa?.cancel();
    _esperaMapa = Timer(const Duration(milliseconds: 600), () {
      final punto = _centro;
      if (punto != null && mounted) _llenarDesdeMapa(punto);
    });
  }

  Future<void> _llenarDesdeMapa(LatLng punto) async {
    setState(() => _buscando = true);
    final Lugar? lugar = await context.read<UbicacionService>().direccionDe(punto);
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _errorDireccion = null;
      _ubicadaComo = null;
      if (lugar != null) {
        _direccion.text = lugar.calle;
        _codigoPostal.text = lugar.codigoPostal;
      }
      // El punto del pin manda: lo escrito ahora corresponde a este punto.
      _textoUbicado = _textoActual;
    });
  }

  // ------------------------------------------------------------ pedido

  double? get _distancia {
    final cocina = _cocina;
    final centro = _centro;
    if (cocina == null || centro == null) return null;
    return distanciaKm(LatLng(cocina.latitud, cocina.longitud), centro);
  }

  bool get _fueraDeZona {
    final d = _distancia;
    return d != null && d > _cocina!.radioRepartoKm;
  }

  Future<void> _confirmar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      // Lo escrito manda: si cambió desde la última búsqueda, se ubica otra vez.
      if (_textoPendiente && !await _ubicarTexto()) return;
      final centro = _centro;
      if (centro == null || !mounted) return;
      if (_fueraDeZona) {
        mostrarError(
          context,
          'Esa dirección está a ${textoDistancia(_distancia!)}; repartimos hasta '
          '${_cocina!.radioRepartoKm.toStringAsFixed(0)} km.',
        );
        return;
      }
      final pedido = await context.read<ApiService>().crearPedido(
            platilloId: widget.platillo.id,
            cantidad: widget.cantidad,
            nombreCliente: _nombre.text.trim(),
            direccionEnvio: _direccion.text.trim(),
            codigoPostal: _codigoPostal.text.trim(),
            latitud: centro.latitude,
            longitud: centro.longitude,
          );
      if (!mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => ConfirmacionScreen(pedido: pedido, cocina: _cocina)),
        (ruta) => ruta.isFirst,
      );
    } on ApiException catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  String? _obligatorio(String? texto, String campo) =>
      (texto ?? '').trim().isEmpty ? 'Escribe $campo' : null;

  @override
  Widget build(BuildContext context) {
    final altoMapa = (MediaQuery.sizeOf(context).height * 0.40).clamp(240.0, 400.0);
    final total = widget.platillo.precioMxn * widget.cantidad;

    return Scaffold(
      body: Column(
        children: [
          SizedBox(height: altoMapa, child: _construirMapa()),
          Expanded(
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                children: [
                  const Text(
                    'Dirección de entrega',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Paleta.oscuro),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Escríbela o mueve el mapa hasta tu domicilio.',
                    style: TextStyle(color: Paleta.gris),
                  ),
                  if (_errorCocina != null) ...[
                    const SizedBox(height: 12),
                    Nota(texto: _errorCocina!, icono: Icons.error_outline_rounded, color: Paleta.error),
                  ],
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _direccion,
                    onChanged: (_) => _alEscribir(),
                    onFieldSubmitted: (_) => _ubicarTexto(),
                    textInputAction: TextInputAction.search,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => _obligatorio(v, 'la calle y el número'),
                    decoration: InputDecoration(
                      hintText: 'Calle, número y colonia',
                      prefixIcon: const Icon(Icons.search_rounded, color: Paleta.oscuro),
                      errorText: _errorDireccion,
                      errorMaxLines: 2,
                      helperText: _ubicadaComo == null ? null : 'En el mapa: $_ubicadaComo',
                      helperMaxLines: 2,
                      helperStyle: const TextStyle(color: Paleta.acento),
                      suffixIcon: _buscando
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _codigoPostal,
                    onChanged: (_) => _alEscribir(),
                    keyboardType: TextInputType.number,
                    maxLength: 5,
                    decoration: const InputDecoration(hintText: 'Código postal', counterText: ''),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nombre,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => _obligatorio(v, 'tu nombre'),
                    decoration: const InputDecoration(
                      hintText: 'Quién recibe',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: BotonPrincipal(
            texto: 'Confirmar pedido · \$${total.toStringAsFixed(0)}',
            cargando: _enviando,
            alTocar: _centro == null || (_fueraDeZona && !_textoPendiente) ? null : _confirmar,
          ),
        ),
      ),
    );
  }

  Widget _construirMapa() {
    final centro = _centro;
    if (centro == null) {
      return const ColoredBox(
        color: Paleta.relleno,
        child: SafeArea(child: VistaCargando(texto: 'Cargando mapa…')),
      );
    }
    final cocina = _cocina;
    final distancia = _distancia;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapa,
          options: MapOptions(
            initialCenter: centro,
            initialZoom: 16,
            minZoom: 4,
            onPositionChanged: (camara, _) => setState(() => _centro = camara.center),
            onMapEvent: _alMoverMapa,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            capaMosaicos(),
            if (cocina != null) MarkerLayer(markers: [marcadorCocina(LatLng(cocina.latitud, cocina.longitud))]),
            atribucionOsm(),
          ],
        ),
        // Pin fijo al centro: el punto de entrega es lo que quede debajo de la punta.
        const IgnorePointer(
          child: Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 48),
              child: PinDestino(tamano: 48),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.topLeft,
              child: BotonCircular(
                icono: Icons.arrow_back_rounded,
                fondo: Colors.white,
                tamano: 42,
                ayuda: 'Volver',
                alTocar: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: distancia == null
                      ? null
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: _fueraDeZona ? Paleta.error : Colors.white,
                            borderRadius: BorderRadius.circular(40),
                            boxShadow: sombraSuave,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            child: Text(
                              _fueraDeZona
                                  ? 'Fuera de zona · ${textoDistancia(distancia)}'
                                  : '${textoDistancia(distancia)} de la cocina',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _fueraDeZona ? Colors.white : Paleta.oscuro,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              BotonCircular(
                icono: Icons.storefront_outlined,
                fondo: Colors.white,
                tamano: 42,
                ayuda: 'Volver a la cocina',
                alTocar: _volverALaCocina,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
