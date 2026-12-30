import 'package:flutter/material.dart';

enum NavIconKind { home, schedule, leave, qr }

class NavIconPainter extends CustomPainter {
  NavIconPainter({
    required this.kind,
    required this.color,
    required this.cut,
    required this.fill,
  });

  NavIconKind kind;
  Color color;
  Color cut;
  double fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    Paint fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: fill);
    Paint inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(color, cut, fill)!;

    switch (kind) {
      case NavIconKind.home:
        Path p = Path()
          ..moveTo(4, 10.2)
          ..lineTo(12, 3.5)
          ..lineTo(20, 10.2)
          ..lineTo(20, 19)
          ..quadraticBezierTo(20, 20.5, 18.5, 20.5)
          ..lineTo(15, 20.5)
          ..lineTo(15, 14.5)
          ..lineTo(9, 14.5)
          ..lineTo(9, 20.5)
          ..lineTo(5.5, 20.5)
          ..quadraticBezierTo(4, 20.5, 4, 19)
          ..close();
        canvas.drawPath(p, fillPaint);
        canvas.drawPath(p, stroke);
      case NavIconKind.schedule:
        RRect r = RRect.fromLTRBR(4, 5.5, 20, 20, Radius.circular(3.5));
        canvas.drawRRect(r, fillPaint);
        canvas.drawRRect(r, stroke);
        canvas.drawLine(Offset(4, 10.5), Offset(20, 10.5), inner);
        canvas.drawLine(Offset(8.5, 3.5), Offset(8.5, 7), stroke);
        canvas.drawLine(Offset(15.5, 3.5), Offset(15.5, 7), stroke);
      case NavIconKind.leave:
        Path p = Path()
          ..moveTo(7, 3.5)
          ..lineTo(14, 3.5)
          ..lineTo(19, 8.5)
          ..lineTo(19, 18.5)
          ..quadraticBezierTo(19, 20.5, 17, 20.5)
          ..lineTo(7, 20.5)
          ..quadraticBezierTo(5, 20.5, 5, 18.5)
          ..lineTo(5, 5.5)
          ..quadraticBezierTo(5, 3.5, 7, 3.5)
          ..close();
        canvas.drawPath(p, fillPaint);
        canvas.drawPath(p, stroke);
        canvas.drawLine(Offset(8.5, 12.5), Offset(15.5, 12.5), inner);
        canvas.drawLine(Offset(8.5, 16), Offset(13, 16), inner);
      case NavIconKind.qr:
        Paint solid = Paint()
          ..style = PaintingStyle.fill
          ..color = color;
        for (Offset o in [Offset(4, 4), Offset(13.5, 4), Offset(4, 13.5)]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(o.dx, o.dy, 6.5, 6.5),
              Radius.circular(2),
            ),
            solid,
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(13.5, 13.5, 3, 3),
            Radius.circular(1),
          ),
          solid,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(17.5, 17.5, 3, 3),
            Radius.circular(1),
          ),
          solid,
        );
    }
  }

  @override
  bool shouldRepaint(NavIconPainter old) =>
      old.kind != kind || old.color != color || old.cut != cut || old.fill != fill;
}

class NavIcon extends StatelessWidget {
  NavIcon({
    super.key,
    required this.kind,
    required this.color,
    required this.cut,
    this.fill = 0,
    this.size = 24,
  });

  final NavIconKind kind;
  final Color color;
  final Color cut;
  final double fill;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: NavIconPainter(kind: kind, color: color, cut: cut, fill: fill),
    );
  }
}
