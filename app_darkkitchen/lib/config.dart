import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración de la app: URL base del backend Django.
///
/// - Emulador Android: http://10.0.2.2:8000 (10.0.2.2 es la PC anfitriona).
/// - Celular físico: http://IP-DE-LA-PC:8000 (misma red Wi-Fi, runserver 0.0.0.0:8000).
/// - Navegador (flutter run -d chrome): http://127.0.0.1:8000.
class Config {
  static const String baseUrlEmulador = 'http://10.0.2.2:8000';
  static const String baseUrlWeb = 'http://127.0.0.1:8000';
  static const Duration timeout = Duration(seconds: 10);

  static String get baseUrlPorDefecto => kIsWeb ? baseUrlWeb : baseUrlEmulador;
}

/// Guarda la URL base con shared_preferences y avisa a quien la escuche.
class ConfiguracionProvider extends ChangeNotifier {
  static const _clave = 'base_url';

  String _baseUrl = Config.baseUrlPorDefecto;
  String get baseUrl => _baseUrl;

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString(_clave) ?? Config.baseUrlPorDefecto;
    notifyListeners();
  }

  Future<void> guardar(String url) async {
    var limpia = url.trim();
    while (limpia.endsWith('/')) {
      limpia = limpia.substring(0, limpia.length - 1);
    }
    _baseUrl = limpia;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, limpia);
    notifyListeners();
  }

  Future<void> restablecer() => guardar(Config.baseUrlPorDefecto);
}
