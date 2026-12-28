import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Vòng tròn tiến độ, ví dụ thời gian còn lại của mã QR.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.progress,
    required this.color,
    required this.track,
    this.size = 64,
    this.stroke = 6,
  });

  final double progress; // từ 0 (trống) đến 1 (đầy vòng)
  final Color color; // màu phần đã đầy
  final Color track; // màu vòng nền
  final double size; // đường kính
  final double stroke; // độ dày nét

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(progress.clamp(0.0, 1.0), color, track, stroke),
    );
  }
}

/// Tự vẽ vòng tròn bằng Canvas.
class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color, this.track, this.stroke);

  final double progress;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // Thu vào nửa nét để nét vẽ không tràn ra ngoài
    final rect = (Offset.zero & size).deflate(stroke / 2);
    // Bút vẽ vòng nền
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    // Bút vẽ phần đã đầy
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, 0, math.pi * 2, false, base); // 2 pi là cả vòng
    if (progress > 0) {
      // Bắt đầu từ đỉnh vòng tròn (-pi/2), quay theo chiều kim đồng hồ
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, fg);
    }
  }

  /// Chỉ vẽ lại khi tiến độ hoặc màu thay đổi.
  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
