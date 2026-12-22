import 'package:flutter/material.dart';

import 'view/face_capture_screen.dart';

/// Lấy vector khuôn mặt của người đang cầm máy. Trả null nếu họ đóng màn hình hoặc hết giờ.
abstract class FaceCapture {
  /// [register] là đăng ký (chụp kỹ hơn), ngược lại là xác thực.
  /// [limit] là thời gian còn lại để hoàn thành.
  Future<List<double>?> capture(BuildContext context, {bool register = false, Duration? limit});
}

/// Dùng camera trước của điện thoại.
class CameraFaceCapture implements FaceCapture {
  const CameraFaceCapture();

  @override
  Future<List<double>?> capture(BuildContext context, {bool register = false, Duration? limit}) =>
      Navigator.of(context, rootNavigator: true).push<List<double>>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => FaceCaptureScreen(register: register, limit: limit),
        ),
      );
}
