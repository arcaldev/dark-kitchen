import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/asistente.dart';
import '../../models/platillo.dart';
import '../../providers/chat_provider.dart';
import '../../providers/modo_provider.dart';
import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estilo_platillo.dart';
import '../../widgets/ui.dart';
import '../detalle_pedido_screen.dart';
import 'detalle_platillo_screen.dart';

/// Chat del comprador (Proyecto 2), pestaña «Ayuda».
///
/// Solo habla con `POST /empaques/api/asistente/` a través de ApiService:
/// los .joblib del asistente viven en el servidor, no en la app. Las acciones
/// que devuelve el bot abren las pantallas «normales» (pedidos, detalle del
/// pedido, detalle del platillo), así el chat y el resto de la app son un solo
/// producto. La conversación vive en ChatProvider para sobrevivir al cambio de
/// pestaña.
class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key});

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _AsistenteScreenState extends State<AsistenteScreen> {
  static const _sugerenciasIniciales = [
    '¿Qué tienen de tacos?',
    '¿Dónde está mi pedido?',
    '¿Por qué mi pedido salió en kit dual?',
    '¿Hasta dónde reparten?',
  ];

  final _texto = TextEditingController();
  final _scroll = ScrollController();
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _bajar();
  }

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _enviar([String? textoDirecto]) async {
    final chat = context.read<ChatProvider>();
    final texto = (textoDirecto ?? _texto.text).trim();
    if (texto.isEmpty || chat.esperando) return;
    _texto.clear();
    _foco.requestFocus(); // en web, Enter le quita el foco al campo
    final envio = chat.enviar(texto, context.read<ApiService>());
    _bajar();
    await envio;
    _bajar();
  }

  void _bajar() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_scroll.hasClients) return;
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      // ListView.builder mide las burbujas al dibujarlas: si la última era más
      // alta de lo estimado, el final se movió durante la animación.
      if (_scroll.hasClients && _scroll.position.pixels < _scroll.position.maxScrollExtent) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _abrir(Widget pantalla) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
  }

  void _ejecutar(AccionAsistente accion, RespuestaAsistente r) {
    switch (accion.tipo) {
      case 'ver_folio':
        final folio = accion.folio ?? r.folio;
        if (folio != null) _abrir(DetallePedidoScreen(folio: folio));
      case 'abrir_pedidos':
        context.read<ModoProvider>().irA(1);
      case 'pedir_platillo':
        final platillo = r.platillos.where((p) => p.id == accion.platilloId).firstOrNull;
        if (platillo != null) _abrir(DetallePlatilloScreen(platillo: platillo));
      case 'ver_catalogo':
        context.read<ModoProvider>().irA(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final mensajes = chat.mensajes;
    return Column(
      children: [
        if (mensajes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    chat.folioContexto == null ? 'Conversación' : 'Pedido ${chat.folioContexto}',
                    style: const TextStyle(color: Paleta.gris, fontSize: 13),
                  ),
                ),
                BotonTexto(texto: 'Nueva conversación', alTocar: chat.esperando ? null : chat.reiniciar),
              ],
            ),
          ),
        Expanded(
          child: mensajes.isEmpty
              ? _Bienvenida(sugerencias: _sugerenciasIniciales, alElegir: _enviar)
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  itemCount: mensajes.length + (chat.esperando ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == mensajes.length) return const _Escribiendo();
                    final m = mensajes[i];
                    final ultimo = i == mensajes.length - 1;
                    if (m.delComprador) return _BurbujaComprador(texto: m.texto);
                    if (m.respuesta == null) {
                      return _BurbujaError(
                        texto: m.texto,
                        alReintentar: chat.esperando ? null : () => chat.reintentar(m, context.read<ApiService>()),
                      );
                    }
                    return _BurbujaAsistente(
                      r: m.respuesta!,
                      mostrarSugerencias: ultimo && !chat.esperando,
                      alSugerir: _enviar,
                      alAccion: (a) => _ejecutar(a, m.respuesta!),
                      alAbrirPlatillo: (p) => _abrir(DetallePlatilloScreen(platillo: p)),
                    );
                  },
                ),
        ),
        // La llave evita que Flutter recree el campo cuando aparece la fila de
        // arriba: si no, se pierde el teclado.
        Padding(
          key: const ValueKey('entrada'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _texto,
            builder: (context, valor, _) {
              final activo = !chat.esperando && valor.text.trim().isNotEmpty;
              return TextField(
                controller: _texto,
                focusNode: _foco,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _enviar(),
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: InputDecoration(
                  hintText: 'Escribe tu pregunta…',
                  suffixIcon: IconButton(
                    tooltip: 'Enviar',
                    onPressed: activo ? () => _enviar() : null,
                    icon: Icon(Icons.arrow_upward_rounded, color: activo ? Paleta.acento : Paleta.gris),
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

// ---------------------------------------------------------------------------
// Bienvenida
// ---------------------------------------------------------------------------

class _Bienvenida extends StatelessWidget {
  final List<String> sugerencias;
  final ValueChanged<String> alElegir;

  const _Bienvenida({required this.sugerencias, required this.alElegir});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: Paleta.acentoOscuro, shape: BoxShape.circle),
            child: const Icon(Icons.support_agent_rounded, color: Colors.white),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          '¿En qué te ayudamos?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Paleta.oscuro),
        ),
        const SizedBox(height: 8),
        const Text(
          'Pregúntame por tu folio, por qué tu pedido salió en bolsa kraft, caja térmica, '
          'hermético sellado o kit dual, el menú, la zona de reparto o la hora de entrega.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Paleta.gris, height: 1.4),
        ),
        const SizedBox(height: 24),
        const Text('Prueba con', textAlign: TextAlign.center, style: TextStyle(color: Paleta.gris, fontSize: 12)),
        const SizedBox(height: 10),
        for (final s in sugerencias)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => alElegir(s),
              borderRadius: BorderRadius.circular(Radios.medio),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: Paleta.borde),
                  borderRadius: BorderRadius.circular(Radios.medio),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(s, style: const TextStyle(color: Paleta.oscuro))),
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: Paleta.gris),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const Text(
          'El empaque lo decide el recomendador; el asistente lo explica y te lleva a '
          'la pantalla donde se calcula.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Paleta.gris, fontSize: 12),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Burbujas
// ---------------------------------------------------------------------------

BorderRadius _forma(bool mio) => BorderRadius.only(
  topLeft: const Radius.circular(18),
  topRight: const Radius.circular(18),
  bottomLeft: Radius.circular(mio ? 18 : 4),
  bottomRight: Radius.circular(mio ? 4 : 18),
);

class _BurbujaComprador extends StatelessWidget {
  final String texto;

  const _BurbujaComprador({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        child: Container(
          margin: const EdgeInsets.only(bottom: 14, left: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: Paleta.acentoOscuro, borderRadius: _forma(true)),
          child: Text(texto, style: const TextStyle(color: Colors.white, height: 1.4)),
        ),
      ),
    );
  }
}

class _BurbujaAsistente extends StatelessWidget {
  final RespuestaAsistente r;
  final bool mostrarSugerencias;
  final ValueChanged<String> alSugerir;
  final ValueChanged<AccionAsistente> alAccion;
  final ValueChanged<Platillo> alAbrirPlatillo;

  const _BurbujaAsistente({
    required this.r,
    required this.mostrarSugerencias,
    required this.alSugerir,
    required this.alAccion,
    required this.alAbrirPlatillo,
  });

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width * 0.86;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: ancho),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(color: Paleta.relleno, borderRadius: _forma(false)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.respuesta, style: const TextStyle(color: Paleta.oscuro, height: 1.45)),
                  if (r.pedido != null) ...[
                    const SizedBox(height: 12),
                    _TarjetaPedido(pedido: r.pedido!),
                  ],
                  if (r.fuentes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Fuente: ${r.fuentes.map((f) => f.titulo).join(' · ')}',
                      style: const TextStyle(color: Paleta.gris, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${r.etiquetaIntencion.toUpperCase()} · ${(r.confianza * 100).round()} %',
            style: const TextStyle(color: Paleta.gris, fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w600),
          ),
          if (r.platillos.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final p in r.platillos) _FilaPlatillo(platillo: p, alTocar: () => alAbrirPlatillo(p)),
          ],
          if (r.acciones.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final a in r.acciones) Pildora(texto: a.etiqueta, alTocar: () => alAccion(a))],
            ),
          ],
          if (mostrarSugerencias && r.sugerencias.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in r.sugerencias)
                  InkWell(
                    onTap: () => alSugerir(s),
                    borderRadius: BorderRadius.circular(Radios.chico),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Paleta.borde),
                        borderRadius: BorderRadius.circular(Radios.chico),
                      ),
                      child: Text(s, style: const TextStyle(fontSize: 13, color: Paleta.texto)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

const _nombreEmpaque = {
  'bolsa_kraft': 'Bolsa kraft',
  'caja_termica': 'Caja térmica',
  'hermetico_sellado': 'Hermético sellado',
  'kit_dual': 'Kit dual',
};

/// Tarjeta compacta del pedido encontrado por folio.
class _TarjetaPedido extends StatelessWidget {
  final PedidoResumen pedido;

  const _TarjetaPedido({required this.pedido});

  @override
  Widget build(BuildContext context) {
    Widget fila(String titulo, String valor) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(titulo, style: const TextStyle(color: Paleta.gris, fontSize: 12.5)),
          ),
          Expanded(child: Text(valor, style: const TextStyle(fontSize: 12.5, color: Paleta.oscuro))),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Paleta.fondo, borderRadius: BorderRadius.circular(Radios.chico)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Folio ', style: TextStyle(color: Paleta.gris, fontSize: 12)),
              Text(
                pedido.folio,
                style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2, color: Paleta.oscuro),
              ),
              const Spacer(),
              Text(
                pedido.estado == 'enviado' ? 'Enviado' : 'Pendiente',
                style: const TextStyle(color: Paleta.acento, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ],
          ),
          if (pedido.platillo != null) fila('Platillo', '${pedido.cantidad} × ${pedido.platillo}'),
          if (pedido.empaque != null) fila('Empaque', _nombreEmpaque[pedido.empaque] ?? pedido.empaque!),
          if (pedido.llegaEntre != null) fila('Llega', pedido.llegaEntre!),
          if (pedido.minutos != null) fila('Traslado', '${pedido.minutos} min'),
          if (pedido.distanciaKm != null) fila('Distancia', '${pedido.distanciaKm!.toStringAsFixed(1)} km'),
          if (pedido.corregidoPorReglas) fila('Reglas', 'Corrigieron la sugerencia del modelo'),
        ],
      ),
    );
  }
}

/// Platillo que mencionó el bot: foto, nombre y precio; al tocarlo abre su detalle.
class _FilaPlatillo extends StatelessWidget {
  final Platillo platillo;
  final VoidCallback alTocar;

  const _FilaPlatillo({required this.platillo, required this.alTocar});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: alTocar,
    borderRadius: BorderRadius.circular(Radios.chico),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvatarPlatillo(id: platillo.id, tamano: 40),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              platillo.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Paleta.oscuro),
            ),
          ),
          const SizedBox(width: 8),
          Text('\$${platillo.precioMxn.toStringAsFixed(0)}', style: const TextStyle(color: Paleta.gris)),
          const Icon(Icons.chevron_right_rounded, color: Paleta.gris, size: 20),
        ],
      ),
    ),
  );
}

class _BurbujaError extends StatelessWidget {
  final String texto;
  final VoidCallback? alReintentar;

  const _BurbujaError({required this.texto, required this.alReintentar});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Expanded(child: Text(texto, style: const TextStyle(color: Paleta.error, height: 1.4))),
          BotonTexto(texto: 'Reintentar', alTocar: alReintentar),
        ],
      ),
    );
  }
}

/// Burbuja del bot mientras el servidor responde.
class _Escribiendo extends StatelessWidget {
  const _Escribiendo();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: Paleta.relleno, borderRadius: _forma(false)),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Paleta.gris)),
          SizedBox(width: 10),
          Text('Escribiendo…', style: TextStyle(color: Paleta.gris)),
        ],
      ),
    ),
  );
}
