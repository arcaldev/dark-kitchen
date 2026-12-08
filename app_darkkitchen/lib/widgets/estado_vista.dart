import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';
import 'ui.dart';

/// Indicador de carga centrado con un texto opcional.
class VistaCargando extends StatelessWidget {
  final String texto;

  const VistaCargando({super.key, this.texto = 'Cargando…'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(height: 16),
          Text(texto, style: const TextStyle(color: Paleta.gris)),
        ],
      ),
    );
  }
}

/// Ícono + título + texto (base de error y vacío).
class _VistaMensaje extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String titulo;
  final String mensaje;
  final Widget? accion;

  const _VistaMensaje({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.mensaje,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: color),
            const SizedBox(height: 20),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Paleta.oscuro),
            ),
            const SizedBox(height: 8),
            Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(color: Paleta.gris)),
            if (accion != null) ...[const SizedBox(height: 24), accion!],
          ],
        ),
      ),
    );
  }
}

/// Error con botón para reintentar (errores de red, 404, etc.).
class VistaError extends StatelessWidget {
  final String mensaje;
  final VoidCallback? alReintentar;

  const VistaError({super.key, required this.mensaje, this.alReintentar});

  @override
  Widget build(BuildContext context) {
    return _VistaMensaje(
      icono: Icons.wifi_off_rounded,
      color: Paleta.error,
      titulo: 'Algo salió mal',
      mensaje: mensaje,
      accion: alReintentar == null
          ? null
          : SizedBox(
              width: 200,
              child: BotonPrincipal(texto: 'Reintentar', alTocar: alReintentar),
            ),
    );
  }
}

/// Mensaje cuando una lista viene vacía.
class VistaVacia extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String mensaje;

  const VistaVacia({super.key, required this.icono, this.titulo = 'Nada por aquí', required this.mensaje});

  @override
  Widget build(BuildContext context) =>
      _VistaMensaje(icono: icono, color: Paleta.gris, titulo: titulo, mensaje: mensaje);
}

void mostrarError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(child: Text(error.toString())),
        ],
      ),
      backgroundColor: Paleta.error,
    ),
  );
}

void mostrarMensaje(BuildContext context, String texto, {IconData icono = Icons.check_circle_rounded}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(icono, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(child: Text(texto)),
        ],
      ),
    ),
  );
}
