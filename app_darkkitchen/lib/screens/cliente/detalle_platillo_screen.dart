import 'package:material_ui/material_ui.dart';

import '../../models/platillo.dart';
import '../../tema/tema.dart';
import '../../widgets/estilo_platillo.dart';
import '../../widgets/ui.dart';
import 'direccion_screen.dart';

/// Detalle de un platillo: foto a todo lo ancho, datos, características,
/// cantidad y «Ordenar».
class DetallePlatilloScreen extends StatefulWidget {
  final Platillo platillo;

  const DetallePlatilloScreen({super.key, required this.platillo});

  @override
  State<DetallePlatilloScreen> createState() => _DetallePlatilloScreenState();
}

class _DetallePlatilloScreenState extends State<DetallePlatilloScreen> {
  int _cantidad = 1;

  @override
  Widget build(BuildContext context) {
    final p = widget.platillo;
    final estilo = EstiloPlatillo.de(p.tipoPlatillo);
    final altoFoto = (MediaQuery.sizeOf(context).height * 0.36).clamp(220.0, 340.0);

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Stack(
                  children: [
                    Hero(
                      tag: 'platillo-${p.id}',
                      child: ImagenPlatillo(id: p.id, alto: altoFoto, radio: 0),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: BotonCircular(
                          icono: Icons.close_rounded,
                          fondo: Colors.white,
                          tamano: 42,
                          ayuda: 'Cerrar',
                          alTocar: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.nombre,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Paleta.oscuro),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '\$${p.precioMxn.toStringAsFixed(0)} · ${estilo.nombre}',
                        style: const TextStyle(fontSize: 16, color: Paleta.texto),
                      ),
                      const SizedBox(height: 14),
                      Text(p.descripcion, style: const TextStyle(color: Paleta.gris, height: 1.5)),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 20,
                        runSpacing: 10,
                        children: [
                          DatoIcono(icono: Icons.timer_outlined, texto: '${p.tiempoPreparacionMin} min'),
                          DatoIcono(icono: Icons.thermostat_rounded, texto: '${p.tempServicioC.round()} °C'),
                          DatoIcono(icono: Icons.scale_outlined, texto: '${p.pesoKg} kg'),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 20),
                      const TituloSeccion('Características'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Caracteristica(p.esFrio ? 'Frío' : 'Caliente'),
                          if (p.esCrujiente) const _Caracteristica('Crujiente'),
                          if (p.porcentajeLiquido > 0) _Caracteristica('${p.porcentajeLiquido.round()} % líquido'),
                          _Caracteristica('${p.pesoKg} kg'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _PanelOrdenar(
            precio: p.precioMxn,
            cantidad: _cantidad,
            disponible: p.disponible,
            alCambiar: (v) => setState(() => _cantidad = v),
            alOrdenar: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => DireccionScreen(platillo: p, cantidad: _cantidad)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Característica del platillo como píldora de texto gris.
class _Caracteristica extends StatelessWidget {
  final String texto;

  const _Caracteristica(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Paleta.relleno, borderRadius: BorderRadius.circular(40)),
      child: Text(
        texto,
        style: const TextStyle(color: Paleta.oscuro, fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );
  }
}

/// Barra inferior: cantidad y botón negro con el total.
class _PanelOrdenar extends StatelessWidget {
  final double precio;
  final int cantidad;
  final bool disponible;
  final ValueChanged<int> alCambiar;
  final VoidCallback alOrdenar;

  const _PanelOrdenar({
    required this.precio,
    required this.cantidad,
    required this.disponible,
    required this.alCambiar,
    required this.alOrdenar,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Paleta.borde))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              SelectorCantidad(valor: cantidad, alCambiar: alCambiar),
              const SizedBox(width: 14),
              Expanded(
                child: BotonPrincipal(
                  texto: disponible ? 'Ordenar · \$${(precio * cantidad).toStringAsFixed(0)}' : 'Agotado',
                  alTocar: disponible ? alOrdenar : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
