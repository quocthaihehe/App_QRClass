import 'dart:math' as math;

import 'package:flutter/material.dart';

class BracketPainter extends CustomPainter {
  BracketPainter(this.color);

  Color color;

  @override
  void paint(Canvas canvas, Size size) {
    double inset = 22.0;
    double len = 34.0;
    double r = 14.0;
    Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    Path path = Path()
      ..moveTo(inset, inset + len)
      ..lineTo(inset, inset + r)
      ..arcToPoint(Offset(inset + r, inset), radius: Radius.circular(r))
      ..lineTo(inset + len, inset);
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(i * math.pi / 2);
      canvas.translate(-size.width / 2, -size.height / 2);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(BracketPainter old) => old.color != color;
}
