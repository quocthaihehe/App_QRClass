import 'dart:math' as math;

/// Khuôn mặt có nằm giữa khung oval không, khi hình camera đứng yên,
/// canh giữa và phủ kín màn hình.
///
/// Chỉ so khoảng cách tới giữa hình, nên hình có soi gương hay không cũng cho kết quả như nhau.
bool isInsideOval({
  required double faceX,
  required double faceY,
  required int frameWidth,
  required int frameHeight,
  required double screenWidth,
  required double screenHeight,
  required double ovalWidth,
  required double ovalHeight,
  required double ovalCenterY,
}) {
  final scale = math.max(screenWidth / frameWidth, screenHeight / frameHeight);
  final dx = (faceX - frameWidth / 2) * scale;
  final dy = (faceY - frameHeight / 2) * scale + screenHeight / 2 - ovalCenterY;
  return dx.abs() < ovalWidth * 0.2 && dy.abs() < ovalHeight * 0.25;
}
