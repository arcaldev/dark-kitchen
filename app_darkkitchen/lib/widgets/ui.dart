import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';

/// Botón redondo gris (volver, cerrar, acciones del encabezado).
class BotonCircular extends StatelessWidget {
  final IconData icono;
  final VoidCallback? alTocar;
  final Color fondo;
  final Color color;
  final double tamano;
  final String? ayuda;

  const BotonCircular({
    super.key,
    required this.icono,
    this.alTocar,
    this.fondo = Paleta.relleno,
    this.color = Paleta.oscuro,
    this.tamano = 46,
    this.ayuda,
  });

  @override
  Widget build(BuildContext context) {
    final boton = Material(
      color: fondo,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: alTocar,
        child: SizedBox.square(
          dimension: tamano,
          child: Icon(icono, color: color, size: tamano * 0.42),
        ),
      ),
    );
    return ayuda == null ? boton : Tooltip(message: ayuda!, child: boton);
  }
}

/// Encabezado de pantalla interna: botón circular para volver y título.
class Encabezado extends StatelessWidget {
  final String titulo;
  final bool mostrarVolver;
  final IconData iconoVolver;
  final List<Widget> acciones;

  const Encabezado({
    super.key,
    required this.titulo,
    this.mostrarVolver = true,
    this.iconoVolver = Icons.chevron_left_rounded,
    this.acciones = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          if (mostrarVolver) ...[
            BotonCircular(icono: iconoVolver, alTocar: () => Navigator.of(context).maybePop()),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Paleta.oscuro),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ...acciones,
        ],
      ),
    );
  }
}

/// Botón principal azul petróleo a todo lo ancho.
class BotonPrincipal extends StatelessWidget {
  final String texto;
  final VoidCallback? alTocar;
  final bool cargando;
  final IconData? icono;
  final Color color;

  const BotonPrincipal({
    super.key,
    required this.texto,
    this.alTocar,
    this.cargando = false,
    this.icono,
    this.color = Paleta.acentoOscuro,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton(
        onPressed: cargando ? null : alTocar,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          disabledBackgroundColor: color.withValues(alpha: 0.45),
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radios.chico)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        child: cargando
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icono != null) ...[Icon(icono, size: 20), const SizedBox(width: 10)],
                  Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }
}

/// Botón secundario: solo texto en azul (acento).
class BotonTexto extends StatelessWidget {
  final String texto;
  final VoidCallback? alTocar;

  const BotonTexto({super.key, required this.texto, this.alTocar});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: alTocar,
      style: TextButton.styleFrom(foregroundColor: Paleta.acento),
      child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}

/// Contenedor blanco con borde fino. Úsalo poco: casi todo va directo sobre el fondo.
class Tarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? alTocar;
  final bool sombra;

  const Tarjeta({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = Paleta.fondo,
    this.alTocar,
    this.sombra = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radios.medio),
        border: color == Paleta.fondo ? Border.all(color: Paleta.borde) : null,
        boxShadow: sombra ? sombraSuave : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Radios.medio),
          onTap: alTocar,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Píldora seleccionable (categorías, filtros, opciones).
class Pildora extends StatelessWidget {
  final String texto;
  final bool seleccionada;
  final VoidCallback? alTocar;

  const Pildora({super.key, required this.texto, this.seleccionada = false, this.alTocar});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionada ? Paleta.acento : Paleta.relleno,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            texto,
            style: TextStyle(
              color: seleccionada ? Colors.white : Paleta.oscuro,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta pequeña en mayúsculas sobre un campo (como «DIRECCIÓN»).
class EtiquetaCampo extends StatelessWidget {
  final String texto;
  final Widget child;

  const EtiquetaCampo({super.key, required this.texto, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          texto,
          style: const TextStyle(fontSize: 13, color: Paleta.texto, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// Título de sección con acción opcional a la derecha.
class TituloSeccion extends StatelessWidget {
  final String texto;
  final Widget? accion;

  const TituloSeccion(this.texto, {super.key, this.accion});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Paleta.oscuro),
            ),
          ),
          ?accion,
        ],
      ),
    );
  }
}

/// Selector de cantidad en una píldora gris: (−) 2 (+).
class SelectorCantidad extends StatelessWidget {
  final int valor;
  final ValueChanged<int> alCambiar;
  final int minimo;
  final int maximo;

  const SelectorCantidad({
    super.key,
    required this.valor,
    required this.alCambiar,
    this.minimo = 1,
    this.maximo = 20,
  });

  Widget _boton(IconData icono, VoidCallback? accion) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: accion,
          child: SizedBox.square(
            dimension: 30,
            child: Icon(icono, size: 18, color: accion == null ? Paleta.gris : Paleta.oscuro),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Paleta.relleno, borderRadius: BorderRadius.circular(40)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _boton(Icons.remove, valor > minimo ? () => alCambiar(valor - 1) : null),
          SizedBox(
            width: 40,
            child: Text(
              '$valor',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Paleta.oscuro, fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
          _boton(Icons.add, valor < maximo ? () => alCambiar(valor + 1) : null),
        ],
      ),
    );
  }
}

/// Dato breve con ícono gris: «⏱ 20 min».
class DatoIcono extends StatelessWidget {
  final IconData icono;
  final String texto;

  const DatoIcono({super.key, required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 18, color: Paleta.gris),
        const SizedBox(width: 6),
        Text(texto, style: const TextStyle(fontWeight: FontWeight.w600, color: Paleta.oscuro)),
      ],
    );
  }
}

/// Logotipo de la marca.
class Logotipo extends StatelessWidget {
  final double tamano;

  const Logotipo({super.key, this.tamano = 28});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Cassy'),
            TextSpan(text: 'Food', style: estiloLogo(tamano: tamano, color: Paleta.acento)),
          ],
        ),
        style: estiloLogo(tamano: tamano),
      );
}

/// Nota en texto plano con un ícono pequeño: sin fondo ni borde de color.
class Nota extends StatelessWidget {
  final String texto;
  final IconData icono;
  final Color color;

  const Nota({
    super.key,
    required this.texto,
    this.icono = Icons.info_outline_rounded,
    this.color = Paleta.gris,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icono, color: color, size: 18)),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(color: Paleta.texto, height: 1.35))),
      ],
    );
  }
}

/// Fila de lista: ícono gris, texto y detalle opcional. Es el formato de
/// todos los resúmenes (dirección, cliente, ventana, empaque…).
class FilaDato extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? detalle;
  final Color colorTexto;

  const FilaDato({
    super.key,
    required this.icono,
    required this.texto,
    this.detalle,
    this.colorTexto = Paleta.oscuro,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 22, color: Paleta.oscuro),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: TextStyle(color: colorTexto, fontWeight: FontWeight.w600, fontSize: 15)),
                if (detalle != null) ...[
                  const SizedBox(height: 2),
                  Text(detalle!, style: const TextStyle(color: Paleta.gris, fontSize: 13)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «02/12 · 19:20» o «—».
String formatoFecha(DateTime? fecha) {
  if (fecha == null) return '—';
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(fecha.day)}/${dos(fecha.month)} · ${dos(fecha.hour)}:${dos(fecha.minute)}';
}
