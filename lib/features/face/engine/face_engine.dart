import 'dart:typed_data';

import 'face_engine_stub.dart' if (dart.library.io) 'face_engine_native.dart' as impl;
import 'face_guide.dart';
import 'face_math.dart';

/// Tìm khuôn mặt và tạo vector đặc trưng ngay trên điện thoại, chạy ở luồng riêng
/// để giao diện không bị khựng. Model nằm sẵn trong app, không tải qua mạng.
abstract class FaceEngine {
  static Future<FaceEngine> open() => impl.openFaceEngine();

  /// [turns] là số lần xoay 90 độ theo chiều kim đồng hồ để ảnh đứng thẳng.
  Future<FaceReading> analyze(YuvFrame frame, int turns);

  Future<void> close();
}

/// Độ sáng trung bình của vùng mặt trong ô ảnh đã đưa về khoảng -1 đến 1.
double brightnessOf(Float32List rgb) {
  var sum = 0.0;
  for (var i = 1; i < rgb.length; i += 3) {
    sum += rgb[i];
  }
  return (sum / (rgb.length / 3) + 1) * 127.5;
}
