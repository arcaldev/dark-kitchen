import 'package:flutter/foundation.dart';

enum Modo { cliente, administrador }

/// Modo actual de la app y pestaña activa. Vive en un provider para que
/// cualquier pantalla (por ejemplo la confirmación de un pedido) pueda
/// cambiar de pestaña sin pasarse callbacks.
class ModoProvider extends ChangeNotifier {
  Modo _modo = Modo.cliente;
  int _pestana = 0;

  Modo get modo => _modo;
  int get pestana => _pestana;
  bool get esAdministrador => _modo == Modo.administrador;

  void cambiarModo(Modo modo) {
    if (modo == _modo) return;
    _modo = modo;
    _pestana = 0;
    notifyListeners();
  }

  void alternar() =>
      cambiarModo(esAdministrador ? Modo.cliente : Modo.administrador);

  void irA(int pestana) {
    if (pestana == _pestana) return;
    _pestana = pestana;
    notifyListeners();
  }
}
