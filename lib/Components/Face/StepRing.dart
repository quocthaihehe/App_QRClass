import 'dart:math' as math;

import 'package:flutter/material.dart';

class StepRing extends CustomPainter {
  StepRing({
    required this.doneSteps,
    required this.active,
    required this.color,
    required this.track,
  });

  int doneSteps;
  bool active;
  Color color;
  Color track;

  @override
  void paint(Canvas canvas, Size size) {
    double stroke = 8.0;
    Rect rect = (Offset.zero & size).deflate(stroke / 2);
    double gap = 0.35;
    double sweep = (math.pi * 2 - gap * 3) / 3;
    for (var i = 0; i < 3; i++) {
      Color col;
      if (i < doneSteps) {
        col = color;
      } else if (i == doneSteps && active) {
        col = color.withValues(alpha: 0.5);
      } else {
        col = track;
      }
      Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = col;
      canvas.drawArc(rect, -math.pi / 2 + gap / 2 + i * (sweep + gap), sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(StepRing old) =>
      old.doneSteps != doneSteps || old.active != active || old.color != color || old.track != track;
}
