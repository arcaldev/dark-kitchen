import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/api_service.dart';
import '../tema/tema.dart';
import '../widgets/estado_vista.dart';
import '../widgets/ui.dart';

/// Cambia la URL base del backend (se guarda con shared_preferences).
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  late final TextEditingController _url;
  bool _probando = false;
  (bool, String)? _resultado;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: context.read<ConfiguracionProvider>().baseUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    await context.read<ConfiguracionProvider>().guardar(_url.text);
    if (mounted) mostrarMensaje(context, 'URL guardada');
  }

  Future<void> _restablecer() async {
    await context.read<ConfiguracionProvider>().restablecer();
    if (!mounted) return;
    setState(() => _url.text = context.read<ConfiguracionProvider>().baseUrl);
  }

  Future<void> _probar() async {
    setState(() {
      _probando = true;
      _resultado = null;
    });
    try {
      final platillos = await ApiService(_url.text.trim()).obtenerPlatillos();
      _resultado = (true, 'Conexión correcta: ${platillos.length} platillos en el catálogo.');
    } on ApiException catch (e) {
      _resultado = (false, e.mensaje);
    } finally {
      if (mounted) setState(() => _probando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resultado = _resultado;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Encabezado(titulo: 'Ajustes'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  EtiquetaCampo(
                    texto: 'Servidor Django',
                    child: TextField(
                      controller: _url,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        hintText: 'http://10.0.2.2:8000',
                        prefixIcon: Icon(Icons.dns_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _Sugerencia(icono: Icons.phone_android_rounded, texto: 'Emulador', url: Config.baseUrlEmulador),
                  const _Sugerencia(icono: Icons.wifi_rounded, texto: 'Celular', url: 'http://IP-de-tu-PC:8000'),
                  const _Sugerencia(icono: Icons.language_rounded, texto: 'Navegador', url: Config.baseUrlWeb),
                  const SizedBox(height: 24),
                  BotonPrincipal(texto: 'Guardar', alTocar: _guardar),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _probando ? null : _probar,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      foregroundColor: Paleta.oscuro,
                      side: const BorderSide(color: Paleta.borde),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radios.chico)),
                    ),
                    child: Text(_probando ? 'Probando…' : 'Probar conexión',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                  Center(child: BotonTexto(texto: 'Restablecer', alTocar: _restablecer)),
                  if (resultado != null) ...[
                    const SizedBox(height: 8),
                    Nota(
                      texto: resultado.$2,
                      icono: resultado.$1 ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                      color: resultado.$1 ? Paleta.acento : Paleta.error,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sugerencia extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String url;

  const _Sugerencia({required this.icono, required this.texto, required this.url});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icono, size: 18, color: Paleta.gris),
          const SizedBox(width: 10),
          SizedBox(width: 84, child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(child: Text(url, style: const TextStyle(color: Paleta.gris, fontSize: 13))),
        ],
      ),
    );
  }
}
