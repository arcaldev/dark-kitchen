import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/platillo.dart';
import '../../services/api_service.dart';
import '../../tema/tema.dart';
import '../../widgets/estado_vista.dart';
import '../../widgets/estilo_platillo.dart';
import '../../widgets/tarjeta_platillo.dart';
import '../../widgets/ui.dart';
import 'detalle_platillo_screen.dart';

enum Orden { recomendado, precioMenor, precioMayor, nombre }

/// Pestaña 1 del cliente: búsqueda, categorías y cuadrícula de platillos.
class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final _busqueda = TextEditingController();
  late Future<List<Platillo>> _platillos;
  String? _tipo;
  Orden _orden = Orden.recomendado;
  bool _soloDisponibles = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  void _cargar() => setState(() => _platillos = context.read<ApiService>().obtenerPlatillos());

  /// Búsqueda, categoría, disponibilidad y orden se aplican sobre la lista ya cargada.
  List<Platillo> _filtrar(List<Platillo> todos) {
    final texto = _busqueda.text.trim().toLowerCase();
    final lista = todos.where((p) {
      if (_tipo != null && p.tipoPlatillo != _tipo) return false;
      if (_soloDisponibles && !p.disponible) return false;
      return texto.isEmpty || p.nombre.toLowerCase().contains(texto) || p.descripcion.toLowerCase().contains(texto);
    }).toList();
    switch (_orden) {
      case Orden.precioMenor:
        lista.sort((a, b) => a.precioMxn.compareTo(b.precioMxn));
      case Orden.precioMayor:
        lista.sort((a, b) => b.precioMxn.compareTo(a.precioMxn));
      case Orden.nombre:
        lista.sort((a, b) => a.nombre.compareTo(b.nombre));
      case Orden.recomendado:
        break;
    }
    return lista;
  }

  Future<void> _mostrarFiltros() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Paleta.fondo,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radios.grande)),
      ),
      builder: (hoja) => StatefulBuilder(
        builder: (hoja, actualizar) {
          void elegir(VoidCallback cambio) {
            setState(cambio);
            actualizar(() {});
          }

          const nombres = {
            Orden.recomendado: 'Recomendado',
            Orden.precioMenor: 'Menor precio',
            Orden.precioMayor: 'Mayor precio',
            Orden.nombre: 'A–Z',
          };
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const TituloSeccion('Ordenar por'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final entrada in nombres.entries)
                        Pildora(
                          texto: entrada.value,
                          seleccionada: _orden == entrada.key,
                          alTocar: () => elegir(() => _orden = entrada.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Solo disponibles', style: TextStyle(fontWeight: FontWeight.w600)),
                    value: _soloDisponibles,
                    onChanged: (v) => elegir(() => _soloDisponibles = v),
                  ),
                  const SizedBox(height: 12),
                  BotonPrincipal(texto: 'Aplicar', alTocar: () => Navigator.pop(hoja)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _abrir(Platillo platillo) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetallePlatilloScreen(platillo: platillo)),
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Platillo>>(
      future: _platillos,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const VistaCargando(texto: 'Cargando menú…');
        }
        if (snapshot.hasError) {
          return VistaError(mensaje: '${snapshot.error}', alReintentar: _cargar);
        }
        final todos = snapshot.data!;
        final tipos = [for (final t in EstiloPlatillo.tipos.keys) if (todos.any((p) => p.tipoPlatillo == t)) t];
        final visibles = _filtrar(todos);

        return RefreshIndicator(
          color: Paleta.oscuro,
          onRefresh: () async => _cargar(),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: TextField(
                    controller: _busqueda,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Busca en CassyFood',
                      prefixIcon: const Icon(Icons.search_rounded, color: Paleta.oscuro),
                      suffixIcon: _busqueda.text.isEmpty
                          ? IconButton(
                              tooltip: 'Ordenar y filtrar',
                              icon: const Icon(Icons.tune_rounded, color: Paleta.oscuro),
                              onPressed: _mostrarFiltros,
                            )
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(_busqueda.clear),
                            ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 64,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                    children: [
                      Pildora(texto: 'Todos', seleccionada: _tipo == null, alTocar: () => setState(() => _tipo = null)),
                      for (final t in tipos) ...[
                        const SizedBox(width: 8),
                        Pildora(
                          texto: EstiloPlatillo.de(t).nombre,
                          seleccionada: _tipo == t,
                          alTocar: () => setState(() => _tipo = _tipo == t ? null : t),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (visibles.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: VistaVacia(
                    icono: Icons.search_off_rounded,
                    titulo: 'Sin resultados',
                    mensaje: 'Prueba con otra palabra o categoría.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 260,
                      mainAxisSpacing: 22,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: visibles.length,
                    itemBuilder: (context, i) =>
                        TarjetaPlatillo(platillo: visibles[i], alTocar: () => _abrir(visibles[i])),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
