import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sistema de diseño de House Finder.
/// Estética editorial: papel cálido, tinta casi negra y un acento terracota.
class HF {
  HF._();

  static const bg = Color(0xFFF2EEE6);
  static const surface = Color(0xFFFBF9F5);
  static const ink = Color(0xFF141413);
  static const muted = Color(0xFF7A756C);
  static const line = Color(0xFFDDD6C9);
  static const accent = Color(0xFFD9502B);
  static const accentSoft = Color(0xFFF6DED4);
  static const sage = Color(0xFF5E6B55);

  /// Tipografía display (serif editorial).
  static TextStyle display(
    double size, {
    Color color = ink,
    FontStyle style = FontStyle.normal,
    FontWeight weight = FontWeight.w400,
    double height = 1.02,
  }) =>
      GoogleFonts.fraunces(
        fontSize: size,
        color: color,
        fontStyle: style,
        fontWeight: weight,
        height: height,
        letterSpacing: -size * 0.03,
      );

  /// Tipografía de texto (sans).
  static TextStyle body(
    double size, {
    Color color = ink,
    FontWeight weight = FontWeight.w400,
    double spacing = 0,
    double height = 1.4,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        color: color,
        fontWeight: weight,
        letterSpacing: spacing,
        height: height,
      );

  /// Etiquetas en mayúsculas espaciadas.
  static TextStyle label(double size, {Color color = muted}) => GoogleFonts.inter(
        fontSize: size,
        color: color,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.6,
      );

  /// Color con opacidad (compatible con todas las versiones de Flutter).
  static Color fade(Color c, double opacity) => c.withAlpha((opacity * 255).round());

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        primary: ink,
        secondary: accent,
        surface: bg,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: body(14, color: surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        labelStyle: body(14, color: muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: ink, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: accent),
        ),
      ),
    );
  }
}
