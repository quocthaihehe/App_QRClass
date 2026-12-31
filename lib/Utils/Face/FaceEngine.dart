import 'dart:typed_data';

import 'FaceEngineStub.dart' if (dart.library.io) 'FaceEngineNative.dart' as impl;
import 'FaceGuide.dart';
import 'FaceMath.dart';

/// Nhận diện khuôn mặt ngay trên điện thoại, chạy ở luồng riêng để không khựng
abstract class FaceEngine {
  static Future<FaceEngine> open() => impl.openFaceEngine();

  Future<FaceReading> analyze(YuvFrame frame, int turns);

  Future<void> close();
}

double brightnessOf(Float32List rgb) {
  var sum = 0.0;
  for (var i = 1; i < rgb.length; i += 3) {
    sum += rgb[i];
  }
  return (sum / (rgb.length / 3) + 1) * 127.5;
}
