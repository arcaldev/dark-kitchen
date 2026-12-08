import 'package:flutter/foundation.dart';

import '../models/asistente.dart';
import '../services/api_service.dart';

/// Estado de la conversación con el asistente. Vive en un provider (y no en el
/// State de la pantalla) para que la conversación no se pierda al cambiar de
/// pestaña: PrincipalScreen reconstruye la pestaña cada vez que se elige.
class ChatProvider extends ChangeNotifier {
  final List<MensajeChat> _mensajes = [];
  bool _esperando = false;

  /// Último folio de la conversación: se manda como contexto al backend.
  String? _folioContexto;

  List<MensajeChat> get mensajes => List.unmodifiable(_mensajes);
  bool get esperando => _esperando;
  String? get folioContexto => _folioContexto;

  Future<void> enviar(String texto, ApiService api) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || _esperando) return;
    _mensajes.add(MensajeChat.comprador(limpio));
    _esperando = true;
    notifyListeners();
    try {
      final r = await api.preguntarAsistente(limpio, folioContexto: _folioContexto);
      _mensajes.add(MensajeChat.asistente(r));
      if (r.folio != null) _folioContexto = r.folio;
    } on ApiException catch (e) {
      _mensajes.add(MensajeChat.error(e.mensaje, reintentar: limpio));
    } finally {
      _esperando = false;
      notifyListeners();
    }
  }

  /// Quita la burbuja de error (y la del comprador, para no duplicarla) y reenvía.
  Future<void> reintentar(MensajeChat fallido, ApiService api) async {
    if (_esperando || fallido.reintentar == null) return;
    _mensajes.remove(fallido);
    final i = _mensajes.lastIndexWhere((m) => m.delComprador && m.texto == fallido.reintentar);
    if (i >= 0) _mensajes.removeAt(i);
    await enviar(fallido.reintentar!, api);
  }

  void reiniciar() {
    _mensajes.clear();
    _folioContexto = null;
    notifyListeners();
  }
}
