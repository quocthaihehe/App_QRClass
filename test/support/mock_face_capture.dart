import 'package:flutter/widgets.dart';
import 'package:qrclass/Components/Face/FaceCapture.dart';

/// Không mở camera, trả luôn một khuôn mặt giả
class MockFaceCapture extends FaceCapture {
  const MockFaceCapture();

  @override
  Future<List<double>?> capture(BuildContext context, {bool register = false, Duration? limit}) async {
    return List<double>.filled(256, 1 / 16);
  }
}
