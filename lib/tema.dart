// Tema visual: paleta naranja/oscuro y tipografia Inter.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const exito = Color(0xFF1DB954); // Spotify green para estados positivos
const peligro = Color(0xFFE5484D);

const radioTarjeta = 18.0;
const radioBoton = 20.0;
const radioPill = 24.0;

// --- Sombras sutiles para dark mode (efecto elevación sin borde) ---
List<BoxShadow> _sombras(Color color, Brightness brillo) {
  if (brillo == Brightness.dark) {
    return [
      BoxShadow(
          color: Colors.black.withAlpha(80),
          blurRadius: 12,
          offset: const Offset(0, 4)),
    ];
  }
  return [
    BoxShadow(
        color: Colors.black.withAlpha(20),
        blurRadius: 8,
        offset: const Offset(0, 2)),
  ];
}

OutlineInputBorder _bordeInput(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radioBoton),
      borderSide: BorderSide.none,
    );

ThemeData construirTema(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;

  // Superficies por capas
  final fondo = oscuro ? const Color(0xFF0F1011) : const Color(0xFFF5F5F7);
  final superficie = oscuro ? const Color(0xFF1A1C1E) : const Color(0xFFFFFFFF);
  final superficie2 =
      oscuro ? const Color(0xFF242628) : const Color(0xFFEDEDF0);
  final superficie3 =
      oscuro ? const Color(0xFF2D3032) : const Color(0xFFE4E4E8);

  final texto = oscuro ? const Color(0xFFF8F8F8) : const Color(0xFF0F1011);
  final suave = oscuro ? const Color(0xFF8E939A) : const Color(0xFF61666C);
  final acento = oscuro ? const Color(0xFFFF8A3D) : const Color(0xFFD9680F);
  final acentoSuave = acento.withAlpha(oscuro ? 35 : 25);

  final esquema = ColorScheme(
    brightness: brillo,
    primary: acento,
    onPrimary: oscuro ? const Color(0xFF1A1208) : Colors.white,
    secondary: acento,
    onSecondary: oscuro ? const Color(0xFF1A1208) : Colors.white,
    tertiary: exito,
    onTertiary: Colors.white,
    error: peligro,
    onError: Colors.white,
    surface: superficie,
    onSurface: texto,
    onSurfaceVariant: suave,
    outline: superficie3,
    surfaceContainerHighest: superficie2,
  );

  // Tipografía Inter
  final base = TextTheme(
    displayLarge: GoogleFonts.inter(fontSize: 57, letterSpacing: -0.3),
    displayMedium: GoogleFonts.inter(fontSize: 45, letterSpacing: -0.2),
    displaySmall: GoogleFonts.inter(fontSize: 34, letterSpacing: -0.5),
    headlineLarge: GoogleFonts.inter(fontSize: 30, letterSpacing: -0.5),
    headlineMedium: GoogleFonts.inter(fontSize: 26, letterSpacing: -0.3),
    headlineSmall: GoogleFonts.inter(fontSize: 22, letterSpacing: -0.2),
    titleLarge: GoogleFonts.inter(fontSize: 20, letterSpacing: -0.2),
    titleMedium: GoogleFonts.inter(fontSize: 16, letterSpacing: 0),
    titleSmall: GoogleFonts.inter(fontSize: 14, letterSpacing: 0),
    bodyLarge: GoogleFonts.inter(fontSize: 16, letterSpacing: 0),
    bodyMedium: GoogleFonts.inter(fontSize: 14, letterSpacing: 0),
    bodySmall: GoogleFonts.inter(fontSize: 12, letterSpacing: 0),
    labelLarge: GoogleFonts.inter(fontSize: 15, letterSpacing: 0),
    labelMedium: GoogleFonts.inter(fontSize: 12, letterSpacing: 0.2),
    labelSmall: GoogleFonts.inter(fontSize: 11, letterSpacing: 0.2),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: fondo,
    canvasColor: fondo,
    splashFactory: InkRipple.splashFactory,
    dividerTheme: DividerThemeData(
        color: superficie3.withAlpha(oscuro ? 80 : 100),
        thickness: 1,
        space: 1),

    textTheme: base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
          fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.0),
      headlineMedium: base.headlineMedium?.copyWith(
          fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.8),
      headlineSmall: base.headlineSmall?.copyWith(
          fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: base.titleLarge?.copyWith(
          fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium:
          base.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 16),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 14),
      labelLarge:
          base.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    ),

    // AppBar: sin elevación, fondo transparente sobre el scaffold
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: GoogleFonts.inter(
        color: texto,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: _bordeInput(superficie2),
      enabledBorder: _bordeInput(superficie2),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radioBoton),
        borderSide: BorderSide(color: acento, width: 2),
      ),
      errorBorder: _bordeInput(peligro),
      focusedErrorBorder: _bordeInput(peligro),
      hintStyle: TextStyle(color: suave, fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: suave, fontWeight: FontWeight.w500),
      prefixIconColor: suave,
      suffixIconColor: suave,
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 58),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioBoton)),
        textStyle: GoogleFonts.inter(
            fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 54),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioBoton)),
        textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 54),
        side: BorderSide.none,
        backgroundColor: superficie2,
        foregroundColor: texto,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioBoton)),
        textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioBoton)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: superficie2,
        foregroundColor: texto,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),

    // FAB: sin elevación, esquinas más redondas
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: acento,
      foregroundColor: esquema.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      extendedTextStyle:
          GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: Colors.transparent,
      indicatorShape: const StadiumBorder(),
      labelTextStyle:
          WidgetStateProperty.resolveWith((states) => GoogleFonts.inter(
                fontSize: 11,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w800
                    : FontWeight.w600,
                color: states.contains(WidgetState.selected) ? acento : suave,
              )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected) ? acento : suave,
          )),
    ),

    // Chips: más redondos (pill style)
    chipTheme: ChipThemeData(
      backgroundColor: superficie2,
      selectedColor: acentoSuave,
      checkmarkColor: acento,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioPill)),
      labelStyle: GoogleFonts.inter(
        color: texto,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),

    // SnackBar: flotante, redondeado
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: superficie,
      contentTextStyle: GoogleFonts.inter(
          color: texto, fontSize: 14, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioTarjeta)),
    ),

    // Dialog: redondeado grande
    dialogTheme: DialogThemeData(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      modalBarrierColor: Colors.black.withAlpha(120),
    ),

    // Cards: sin elevación por defecto, fondo de superficie
    cardTheme: CardThemeData(
      color: superficie,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioTarjeta)),
    ),

    // ListTile: más espacioso
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radioTarjeta)),
      titleTextStyle:
          GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
      subtitleTextStyle: GoogleFonts.inter(fontSize: 13, color: suave),
    ),

    // ProgressIndicator: naranja
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: acento,
      linearTrackColor: superficie3,
    ),

    // Switch: naranja cuando está activo
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return acento;
        return suave;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return acento.withAlpha(80);
        return superficie3;
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// Sombra sutil para tarjetas elevadas.
List<BoxShadow> sombraTarjeta(Brightness brillo) =>
    _sombras(Colors.black, brillo);

/// Texto secundario.
TextStyle etiqueta(BuildContext context) => GoogleFonts.inter(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

/// Texto de sección.
TextStyle seccionHeader(BuildContext context) => GoogleFonts.inter(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.8,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

Color superficieDe(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHighest;
