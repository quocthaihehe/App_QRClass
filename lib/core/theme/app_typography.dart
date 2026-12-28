import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Ba kiểu chữ của app. Cách dùng: AppText.body(cỡ chữ, màu).
class AppText {
  AppText._();

  /// Chữ tiêu đề, đậm. [spacing] là độ giãn chữ, số âm thì chữ sát nhau hơn.
  static TextStyle display(double size, Color color,
      {FontWeight weight = FontWeight.w700, double spacing = 0, double? height}) {
    return GoogleFonts.bricolageGrotesque(
      fontSize: size,
      fontWeight: weight, // độ đậm
      color: color,
      letterSpacing: size * spacing, // khoảng cách giữa các chữ cái
      height: height, // khoảng cách giữa các dòng
    );
  }

  /// Chữ nội dung bình thường.
  static TextStyle body(double size, Color color,
      {FontWeight weight = FontWeight.w500, double? height}) {
    return display(size, color, weight: weight, height: height);
  }

  /// Chữ có độ rộng đều nhau, dùng cho giờ và mã số để các con số thẳng hàng.
  static TextStyle mono(double size, Color color, {FontWeight weight = FontWeight.w500}) {
    return GoogleFonts.jetBrainsMono(fontSize: size, fontWeight: weight, color: color);
  }
}
