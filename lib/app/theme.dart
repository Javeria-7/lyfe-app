// Lyfe's look: colours and fonts in ONE place.
// Change a colour here and it changes across the whole app.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class LyfeColors {
  LyfeColors._();

  // Backgrounds
  static const bg = Color(0xFF100D18);
  static const bgDeep = Color(0xFF0B0914);
  static const surface = Color(0xFF1C1727);
  static const surfaceHigh = Color(0xFF2A2338);
  static const field = Color(0xFF1A1524);
  static const border = Color(0xFF352C45);

  // Text
  static const text = Color(0xFFF5F1FF);
  static const soft = Color(0xFFC4BAD6);
  static const muted = Color(0xFFA99DBB);

  // Accents (the glow colours)
  static const lime = Color(0xFFD8FF6B);
  static const violet = Color(0xFFA98BFF);
  static const lavender = Color(0xFFC9B8FF);
  static const cyan = Color(0xFF5EE6F0);
  static const peach = Color(0xFFFFB38A);
  static const mint = Color(0xFF7BE8C2);
  static const pink = Color(0xFFFF6FB1);

  // Main button gradient
  static const ctaStart = Color(0xFF7C3AED);
  static const ctaEnd = Color(0xFFDB2777);
}

/// Rounded "Fredoka" font for headings.
TextStyle lyfeDisplay(double size,
        {Color color = LyfeColors.text, FontWeight weight = FontWeight.w700}) =>
    GoogleFonts.fredoka(fontSize: size, fontWeight: weight, color: color, height: 1.1);

ThemeData buildLyfeTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);

  OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c, width: 1.5),
      );

  return base.copyWith(
    scaffoldBackgroundColor: LyfeColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: LyfeColors.violet,
      secondary: LyfeColors.lime,
      surface: LyfeColors.surface,
      error: LyfeColors.peach,
    ),
    // "Plus Jakarta Sans" for all normal text
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
      bodyColor: LyfeColors.text,
      displayColor: LyfeColors.text,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: LyfeColors.field,
      hintStyle: const TextStyle(color: Color(0xFF8F84A3)),
      labelStyle: const TextStyle(color: LyfeColors.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(LyfeColors.border),
      enabledBorder: border(LyfeColors.border),
      focusedBorder: border(LyfeColors.violet),
      errorBorder: border(LyfeColors.peach),
      focusedErrorBorder: border(LyfeColors.peach),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: LyfeColors.surfaceHigh,
      contentTextStyle: TextStyle(color: LyfeColors.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
