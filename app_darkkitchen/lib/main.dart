import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'providers/chat_provider.dart';
import 'providers/modo_provider.dart';
import 'screens/principal_screen.dart';
import 'services/api_service.dart';
import 'services/ubicacion_service.dart';
import 'tema/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configuracion = ConfiguracionProvider();
  await configuracion.cargar();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: configuracion),
        ChangeNotifierProvider(create: (_) => ModoProvider()),
        // La conversación con el asistente sobrevive al cambio de pestaña.
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        // El repositorio se vuelve a crear cuando cambia la URL base en Ajustes.
        ProxyProvider<ConfiguracionProvider, ApiService>(
          update: (_, config, _) => ApiService(config.baseUrl),
        ),
        ProxyProvider<ApiService, UbicacionService>(update: (_, api, _) => UbicacionService(api)),
      ],
      child: const AppCassyFood(),
    ),
  );
}

class AppCassyFood extends StatelessWidget {
  const AppCassyFood({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CassyFood',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      home: const PrincipalScreen(),
    );
  }
}
