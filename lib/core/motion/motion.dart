import 'package:flutter/animation.dart';

/// Thời lượng và đường cong dùng chung, không đặt số trực tiếp trong widget.
class Motion {
  Motion._();

  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1);
  static const Curve dot = Cubic(0.34, 1.8, 0.64, 1);
  static const Curve standard = Curves.easeOutCubic;

  static const Duration press = Duration(milliseconds: 120);
  static const Duration color = Duration(milliseconds: 260);
  static const Duration dotMove = Duration(milliseconds: 380);
  static const Duration qrCell = Duration(milliseconds: 480);
  static const Duration theme = Duration(milliseconds: 300);
  static const Duration navSlide = Duration(milliseconds: 320);
}
