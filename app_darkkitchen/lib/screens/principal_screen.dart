import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/modo_provider.dart';
import '../tema/tema.dart';
import '../widgets/ui.dart';
import 'admin/cocina_screen.dart';
import 'admin/formulario_recomendacion_screen.dart';
import 'admin/ordenes_admin_screen.dart';
import 'ajustes_screen.dart';
import 'cliente/catalogo_screen.dart';
import 'cliente/asistente_screen.dart';
import 'cliente/mis_ordenes_screen.dart';

/// Una pestaña de la barra inferior. [titulo] es el encabezado de la pantalla
/// (null = logotipo de CassyFood) y [etiqueta] el texto bajo el ícono.
/// [icono] es el contorno (inactiva) y [iconoActivo] el relleno.
class _Pestana {
  final String? titulo;
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
  final Widget pantalla;

  const _Pestana(this.titulo, this.etiqueta, this.icono, this.iconoActivo, this.pantalla);
}

const _pestanasCliente = [
  _Pestana(null, 'Inicio', Icons.home_outlined, Icons.home_rounded, CatalogoScreen()),
  _Pestana('Pedidos', 'Pedidos', Icons.receipt_long_outlined, Icons.receipt_long_rounded, MisOrdenesScreen()),
  _Pestana('Ayuda', 'Ayuda', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, AsistenteScreen()),
];

const _pestanasAdmin = [
  _Pestana('Pedidos', 'Pedidos', Icons.receipt_long_outlined, Icons.receipt_long_rounded, OrdenesAdminScreen()),
  _Pestana(
    'Recomendador',
    'Recomendador',
    Icons.auto_awesome_outlined,
    Icons.auto_awesome_rounded,
    FormularioRecomendacion(),
  ),
  _Pestana('Detalles negocio', 'Negocio', Icons.storefront_outlined, Icons.storefront_rounded, CocinaScreen()),
];

/// Pantalla raíz: título de la pestaña con avatar, contenido y barra inferior.
class PrincipalScreen extends StatelessWidget {
  const PrincipalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final modo = context.watch<ModoProvider>();
    final pestanas = modo.esAdministrador ? _pestanasAdmin : _pestanasCliente;
    final actual = pestanas[modo.pestana];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _EncabezadoPrincipal(titulo: actual.titulo),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey('${modo.modo.name}-${modo.pestana}'),
                child: actual.pantalla,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BarraInferior(pestanas: pestanas, indice: modo.pestana, alElegir: modo.irA),
    );
  }
}

class _EncabezadoPrincipal extends StatelessWidget {
  final String? titulo;

  const _EncabezadoPrincipal({required this.titulo});

  @override
  Widget build(BuildContext context) {
    final esAdmin = context.watch<ModoProvider>().esAdministrador;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: titulo == null
                ? const Logotipo()
                : Text(
                    titulo!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Paleta.oscuro),
                  ),
          ),
          Tooltip(
            message: esAdmin ? 'Administrador' : 'Cliente',
            child: Material(
              color: esAdmin ? Paleta.acentoOscuro : Paleta.relleno,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _mostrarMenuCuenta(context),
                child: SizedBox.square(
                  dimension: 44,
                  child: Icon(
                    esAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline_rounded,
                    color: esAdmin ? Colors.white : Paleta.oscuro,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hoja inferior del avatar: cambiar entre cliente y administrador, y ajustes.
void _mostrarMenuCuenta(BuildContext context) {
  final modo = context.read<ModoProvider>();
  showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radios.grande))),
    builder: (hoja) {
      Widget opcion(Modo valor, String titulo) {
        final elegido = modo.modo == valor;
        return InkWell(
          onTap: () {
            modo.cambiarModo(valor);
            Navigator.pop(hoja);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: elegido ? Paleta.oscuro : Paleta.gris,
                    ),
                  ),
                ),
                if (elegido) const Icon(Icons.check_rounded, color: Paleta.acento, size: 26),
              ],
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Paleta.borde, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 12),
              opcion(Modo.cliente, 'Cliente'),
              const Divider(indent: 24, endIndent: 24),
              opcion(Modo.administrador, 'Administrador'),
              const SizedBox(height: 8),
              Align(
                child: BotonTexto(
                  texto: 'Ajustes del servidor',
                  alTocar: () {
                    Navigator.pop(hoja);
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AjustesScreen()));
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Barra inferior flotante: cápsula blanca separada de los bordes. Un
/// contenedor azul se desliza bajo la pestaña activa, cuyo ícono (relleno)
/// y texto van en blanco; las demás quedan con ícono de contorno en gris.
class _BarraInferior extends StatelessWidget {
  final List<_Pestana> pestanas;
  final int indice;
  final ValueChanged<int> alElegir;

  const _BarraInferior({required this.pestanas, required this.indice, required this.alElegir});

  static const _duracion = Duration(milliseconds: 280);
  static const _curva = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Paleta.fondo,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Container(
            height: 66,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Paleta.fondo,
              borderRadius: BorderRadius.circular(Radios.grande + 4),
              border: Border.all(color: Paleta.borde),
              boxShadow: const [
                BoxShadow(color: Color(0x12173E43), blurRadius: 24, offset: Offset(0, 8)),
              ],
            ),
            child: Stack(
              children: [
                // Indicador que se desliza hasta la pestaña elegida.
                AnimatedAlign(
                  duration: _duracion,
                  curve: _curva,
                  alignment: Alignment(pestanas.length == 1 ? 0 : -1 + 2 * indice / (pestanas.length - 1), 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / pestanas.length,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Paleta.acento,
                        borderRadius: BorderRadius.circular(Radios.grande),
                        boxShadow: const [
                          BoxShadow(color: Color(0x332F7E8A), blurRadius: 10, offset: Offset(0, 4)),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < pestanas.length; i++)
                      Expanded(
                        child: _ElementoBarra(
                          pestana: pestanas[i],
                          activa: indice == i,
                          alTocar: () => alElegir(i),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ElementoBarra extends StatelessWidget {
  final _Pestana pestana;
  final bool activa;
  final VoidCallback alTocar;

  const _ElementoBarra({required this.pestana, required this.activa, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final color = activa ? Colors.white : Paleta.gris;
    return Semantics(
      selected: activa,
      button: true,
      label: pestana.etiqueta,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(Radios.grande),
        splashColor: activa ? Colors.white24 : Paleta.acento.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: activa ? 1.08 : 1,
              duration: _BarraInferior._duracion,
              curve: _BarraInferior._curva,
              child: Icon(activa ? pestana.iconoActivo : pestana.icono, color: color, size: 23),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: _BarraInferior._duracion,
              style: TextStyle(
                fontFamily: DefaultTextStyle.of(context).style.fontFamily,
                fontSize: 11.5,
                fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
              child: Text(pestana.etiqueta, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
