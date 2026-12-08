import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';

/// Nombre legible de cada tipo de platillo (categorías del catálogo).
class EstiloPlatillo {
  final String nombre;

  const EstiloPlatillo(this.nombre);

  static const tipos = {
    'hamburguesas': EstiloPlatillo('Hamburguesas'),
    'pizza': EstiloPlatillo('Pizza'),
    'ramen': EstiloPlatillo('Ramen'),
    'sushi': EstiloPlatillo('Sushi'),
    'tacos': EstiloPlatillo('Tacos'),
    'ensaladas': EstiloPlatillo('Ensaladas'),
    'postres': EstiloPlatillo('Postres'),
    'alitas': EstiloPlatillo('Alitas'),
  };

  static EstiloPlatillo de(String tipo) => tipos[tipo] ?? EstiloPlatillo(tipo);
}

/// Ruta de la foto de un platillo. Las fotos viven en assets/platillos/ y se
/// reemplazan por la imagen real del producto con el mismo nombre.
String rutaFotoPlatillo(int? id) => 'assets/platillos/platillo_$id.jpg';
const _rutaSinFoto = 'assets/platillos/sin_imagen.jpg';

/// Foto del platillo recortada a su caja. Si falta el archivo usa
/// sin_imagen.jpg y, como último recurso, un bloque gris.
class ImagenPlatillo extends StatelessWidget {
  final int? id;
  final double? alto;
  final double? ancho;
  final double radio;

  const ImagenPlatillo({super.key, required this.id, this.alto, this.ancho, this.radio = Radios.medio});

  @override
  Widget build(BuildContext context) {
    Widget gris(BuildContext _, Object _, StackTrace? _) => const ColoredBox(color: Paleta.relleno);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: SizedBox(
        height: alto,
        width: ancho ?? double.infinity,
        child: Image.asset(
          rutaFotoPlatillo(id),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Image.asset(_rutaSinFoto, fit: BoxFit.cover, errorBuilder: gris),
        ),
      ),
    );
  }
}

/// Foto cuadrada pequeña del platillo (listas de pedidos).
class AvatarPlatillo extends StatelessWidget {
  final int? id;
  final double tamano;

  const AvatarPlatillo({super.key, required this.id, this.tamano = 56});

  @override
  Widget build(BuildContext context) =>
      ImagenPlatillo(id: id, alto: tamano, ancho: tamano, radio: Radios.chico);
}
