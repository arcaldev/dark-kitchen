import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Paleta única de la app (CassyFood). Casi todo es blanco, grises y negro;
/// el azul petróleo marca lo que se puede accionar o está seleccionado
/// (botones, categoría elegida, pestaña activa, marcadores) y detalles
/// puntuales (enlaces, ventana de entrega, pin del mapa, campo enfocado).
abstract final class Paleta {
  /// Negro de la marca: botones, selección y textos fuertes.
  static const primario = Color(0xFF121212);
  static const primarioOscuro = Color(0xFF121212);

  /// Gris muy claro para fondos de campos, píldoras y marcadores.
  static const primarioSuave = Color(0xFFF3F3F3);

  /// Azul petróleo medio: enlaces, selección, pin del mapa.
  static const acento = Color(0xFF2F7E8A);

  /// Fondo azul muy claro para marcadores e indicadores.
  static const acentoSuave = Color(0xFFE3F0F2);

  /// Azul petróleo profundo: botones principales y pestaña activa.
  static const acentoOscuro = Color(0xFF173E43);

  static const oscuro = Color(0xFF121212);
  static const texto = Color(0xFF3D3D3D);
  static const gris = Color(0xFF8A8A8A);
  static const relleno = Color(0xFFF3F3F3);
  static const borde = Color(0xFFEAEAEA);
  static const fondo = Color(0xFFFFFFFF);
  static const error = Color(0xFFD93025);
}

/// Radios de esquina usados en toda la app.
abstract final class Radios {
  static const chico = 10.0;
  static const medio = 14.0;
  static const grande = 20.0;
}

/// Sombra apenas perceptible (solo para elementos que flotan sobre el mapa).
const sombraSuave = [
  BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
];

/// Logotipo: Sen muy grueso, sin fuente decorativa.
TextStyle estiloLogo({double tamano = 28, Color color = Paleta.oscuro}) => GoogleFonts.sen(
      fontSize: tamano,
      color: color,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
    );

ThemeData temaClaro() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Paleta.acento,
      primary: Paleta.primario,
      secondary: Paleta.acento,
      surface: Paleta.fondo,
      error: Paleta.error,
    ),
    scaffoldBackgroundColor: Paleta.fondo,
    splashFactory: InkSparkle.splashFactory,
  );
  final textos = GoogleFonts.senTextTheme(base.textTheme).apply(
    bodyColor: Paleta.texto,
    displayColor: Paleta.oscuro,
  );
  final bordeCampo = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radios.chico),
    borderSide: BorderSide.none,
  );
  return base.copyWith(
    textTheme: textos,
    dividerTheme: const DividerThemeData(color: Paleta.borde, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Paleta.relleno,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: Paleta.gris),
      border: bordeCampo,
      enabledBorder: bordeCampo,
      focusedBorder: bordeCampo.copyWith(
        borderSide: const BorderSide(color: Paleta.acento, width: 1.4),
      ),
      errorBorder: bordeCampo.copyWith(borderSide: const BorderSide(color: Paleta.error)),
      prefixIconColor: Paleta.gris,
      suffixIconColor: Paleta.gris,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Paleta.acento,
      selectionColor: Paleta.acentoSuave,
      selectionHandleColor: Paleta.acento,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Paleta.oscuro,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radios.chico)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Paleta.fondo,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radios.grande)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Paleta.fondo,
      surfaceTintColor: Colors.transparent,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Paleta.acento),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (estados) => estados.contains(WidgetState.selected) ? Paleta.acento : Paleta.borde,
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
