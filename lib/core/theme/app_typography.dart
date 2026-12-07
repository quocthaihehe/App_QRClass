import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bricolage Grotesque cho chữ chính, JetBrains Mono cho giờ giấc.
/// [spacing] tính theo em (ví dụ -0.05 ứng với letter-spacing -0.05em).
class AppText {
  AppText._();

  static TextStyle display(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w700,
    double spacing = 0,
    double? height,
  }) {
    return GoogleFonts.bricolageGrotesque(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: size * spacing,
      height: height,
    );
  }

  static TextStyle body(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w500,
    double? height,
  }) {
    return GoogleFonts.bricolageGrotesque(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  static TextStyle mono(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w500,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }
}
