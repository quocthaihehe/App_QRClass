import 'package:flutter/material.dart';

class AppText {
  AppText._();

  static const String fontFamily = 'BricolageGrotesque';
  static const String monoFamily = 'JetBrainsMono';

  static TextStyle display(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w700,
    double spacing = 0,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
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
    return TextStyle(
      fontFamily: fontFamily,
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
    return TextStyle(
      fontFamily: monoFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }
}
