import 'package:flutter/animation.dart';

/// Thời lượng và kiểu chuyển động dùng chung, để cả app chuyển động giống nhau.
class Motion {
  Motion._();

  // Kiểu chuyển động
  static const Curve spring = Cubic(0.34, 1.56, 0.64, 1); // nảy nhẹ
  static const Curve dot = Cubic(0.34, 1.8, 0.64, 1); // nảy mạnh hơn
  static const Curve standard = Curves.easeOutCubic; // nhanh rồi chậm dần

  // Thời lượng
  static const Duration press = Duration(milliseconds: 120); // nhấn nút
  static const Duration color = Duration(milliseconds: 260); // đổi màu
  static const Duration dotMove = Duration(milliseconds: 380); // dấu chấm ở thanh điều hướng
  static const Duration qrCell = Duration(milliseconds: 480); // ô vuông ở màn quét
  static const Duration navSlide = Duration(milliseconds: 320); // ẩn hiện thanh điều hướng
}
