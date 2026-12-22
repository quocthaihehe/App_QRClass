import 'package:flutter/material.dart';

class PaletteColors {
  const PaletteColors({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
  });

  final Color bg;
  final Color card;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;
}

class PaletteSpec {
  const PaletteSpec({required this.light, required this.dark});

  final PaletteColors light;
  final PaletteColors dark;

  PaletteColors of(Brightness b) => b == Brightness.dark ? dark : light;
}

class AppPalettes {
  AppPalettes._();

  /// Bảng màu duy nhất của app: cam gốc, có bản sáng và bản tối.
  static const orange = PaletteSpec(
    light: PaletteColors(
      bg: Color(0xFFF2F4F7),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF14161A),
      muted: Color(0xFF5B6270),
      accent: Color(0xFFFF5A1F),
      onAccent: Color(0xFF1A0E08),
    ),
    dark: PaletteColors(
      bg: Color(0xFF0E1013),
      card: Color(0xFF181B20),
      text: Color(0xFFF2F4F7),
      muted: Color(0xFF9AA1AD),
      accent: Color(0xFFFF5A1F),
      onAccent: Color(0xFF1A0E08),
    ),
  );
}
