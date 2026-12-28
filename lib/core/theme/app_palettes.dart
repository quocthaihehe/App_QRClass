import 'package:flutter/material.dart';

/// Tên các bảng màu người dùng chọn được trong Hồ sơ.
enum PaletteId { orange, navy, paper }

/// Sáu màu cơ bản của một bảng màu.
class PaletteColors {
  const PaletteColors({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
  });

  final Color bg; // nền màn hình
  final Color card; // nền thẻ
  final Color text; // chữ chính
  final Color muted; // chữ phụ
  final Color accent; // màu nhấn
  final Color onAccent; // chữ trên màu nhấn
}

/// Một bảng màu đầy đủ, gồm bản sáng và bản tối.
class PaletteSpec {
  const PaletteSpec({
    required this.id,
    required this.name,
    required this.light,
    required this.dark,
  });

  final PaletteId id; // tên dùng để lưu lại lựa chọn
  final String name; // tên hiện cho người dùng
  final PaletteColors light; // màu khi nền sáng
  final PaletteColors dark; // màu khi nền tối

  /// Lấy bản sáng hoặc bản tối.
  PaletteColors of(Brightness b) => b == Brightness.dark ? dark : light;
}

/// Ba bảng màu của app. Mã màu viết dạng 0xFFRRGGBB.
class AppPalettes {
  AppPalettes._();

  static const orange = PaletteSpec(
    id: PaletteId.orange,
    name: 'Cam gốc',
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

  /// Danh sách để hiện trong Hồ sơ.
  static const all = <PaletteSpec>[orange, navy, paper];

  /// Tìm bảng màu theo tên.
  static PaletteSpec byId(PaletteId id) => all.firstWhere((p) => p.id == id);
}
