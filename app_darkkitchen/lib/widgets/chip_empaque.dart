import 'package:material_ui/material_ui.dart';

import '../tema/tema.dart';

/// Nombre legible de cada empaque.
class EstiloEmpaque {
  final String nombre;

  const EstiloEmpaque(this.nombre);

  static const _nombres = {
    'bolsa_kraft': 'Bolsa kraft',
    'caja_termica': 'Caja térmica',
    'hermetico_sellado': 'Hermético sellado',
    'kit_dual': 'Kit dual',
  };

  static EstiloEmpaque de(String empaque) => EstiloEmpaque(_nombres[empaque] ?? empaque);
}

/// Marcador de texto: el mismo color para empaques y estados; solo cambia el texto.
class Marcador extends StatelessWidget {
  final String texto;
  final bool grande;

  const Marcador(this.texto, {super.key, this.grande = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: grande ? 16 : 10, vertical: grande ? 9 : 5),
      decoration: BoxDecoration(color: Paleta.acentoSuave, borderRadius: BorderRadius.circular(40)),
      child: Text(
        texto,
        style: TextStyle(
          color: Paleta.acentoOscuro,
          fontWeight: FontWeight.w700,
          fontSize: grande ? 15 : 12,
        ),
      ),
    );
  }
}

/// Marcador con el nombre del empaque.
class ChipEmpaque extends StatelessWidget {
  final String empaque;
  final bool grande;

  const ChipEmpaque({super.key, required this.empaque, this.grande = false});

  @override
  Widget build(BuildContext context) => Marcador(EstiloEmpaque.de(empaque).nombre, grande: grande);
}
