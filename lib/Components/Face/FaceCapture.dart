import 'package:flutter/material.dart';

import '../../Views/Face/FaceCaptureView.dart';

/// Mở màn chụp khuôn mặt, trả dãy 256 số. Bấm quay lại hoặc hết giờ thì trả null
class FaceCapture {
  const FaceCapture();

  Future<List<double>?> capture(BuildContext context, {bool register = false, Duration? limit}) {
    return Navigator.of(context, rootNavigator: true).push<List<double>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => FaceCaptureView(register: register, limit: limit),
      ),
    );
  }
}
