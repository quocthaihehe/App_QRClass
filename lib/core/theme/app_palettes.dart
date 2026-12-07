import 'package:flutter/material.dart';

enum PaletteId { orange, navy, paper }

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
  const PaletteSpec({
    required this.id,
    required this.name,
    required this.note,
    required this.light,
    required this.dark,
  });

  final PaletteId id;
  final String name;
  final String note;
  final PaletteColors light;
  final PaletteColors dark;

  PaletteColors of(Brightness b) => b == Brightness.dark ? dark : light;
}

class AppPalettes {
  AppPalettes._();

  static const orange = PaletteSpec(
    id: PaletteId.orange,
    name: 'Cam gốc',
    note: 'Nổi bật, năng động',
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

  static const navy = PaletteSpec(
    id: PaletteId.navy,
    name: 'Xanh navy & vàng',
    note: 'Chững chạc, học thuật',
    light: PaletteColors(
      bg: Color(0xFFF1F3F7),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF1C2D52),
      muted: Color(0xFF56607A),
      accent: Color(0xFFE8A317),
      onAccent: Color(0xFF1F1400),
    ),
    dark: PaletteColors(
      bg: Color(0xFF101A30),
      card: Color(0xFF141D31),
      text: Color(0xFFEEF1F7),
      muted: Color(0xFF9AA3B8),
      accent: Color(0xFFE8A317),
      onAccent: Color(0xFF1F1400),
    ),
  );

  static const paper = PaletteSpec(
    id: PaletteId.paper,
    name: 'Giấy thi & mực xanh',
    note: 'Dịu mắt, như tờ đề thi',
    light: PaletteColors(
      bg: Color(0xFFF6F4EF),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF1B1A17),
      muted: Color(0xFF625E55),
      accent: Color(0xFF1F3A93),
      onAccent: Color(0xFFFFFFFF),
    ),
    dark: PaletteColors(
      bg: Color(0xFF0F1220),
      card: Color(0xFF181C2D),
      text: Color(0xFFF0F1F6),
      muted: Color(0xFF9CA1B5),
      accent: Color(0xFF6E8CF0),
      onAccent: Color(0xFF0A1230),
    ),
  );

  static const all = <PaletteSpec>[orange, navy, paper];

  static PaletteSpec byId(PaletteId id) => all.firstWhere((p) => p.id == id);
}
