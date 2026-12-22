import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/features/face/engine/face_guide.dart';
import 'package:qrclass/features/face/engine/face_math.dart';
import 'package:qrclass/features/face/engine/preview_fit.dart';

/// Khuôn mặt rộng 200 px giữa ảnh 480x640, mũi lệch theo [turn].
DetectedFace _face(double turn, {double width = 200, double x = 240}) {
  final h = width / 2;
  return DetectedFace(
    left: x - h,
    top: 320 - h,
    right: x + h,
    bottom: 320 + h,
    points: [x - 40, 290, x + 40, 290, x + turn * h, 320, x, 350, x - h, 300, x + h, 300],
    score: 0.95,
  );
}

Float32List _person(int seed) {
  final r = math.Random(seed);
  return FaceVector.normalize(List.generate(256, (_) => r.nextDouble() - 0.5));
}

void main() {
  late Duration now;
  void feed(FaceGuide g, double turn, {int times = 1, int person = 1, double width = 200}) {
    for (var i = 0; i < times; i++) {
      now += const Duration(milliseconds: 150);
      g.add(
        FaceReading(faces: [_face(turn, width: width)], width: 480, height: 640, vector: _person(person)),
        now,
      );
    }
  }

  setUp(() => now = Duration.zero);

  test('mức quay đầu: nhìn thẳng là 0, hai bên trái dấu', () {
    expect(_face(0).turn, closeTo(0, 1e-9));
    expect(_face(0.5).turn, closeTo(0.5, 1e-9));
    expect(_face(-0.5).turn, closeTo(-0.5, 1e-9));
    expect(_face(0).isUpright, isTrue);
  });

  test('điểm danh: nhìn thẳng rồi quay một bên', () {
    final g = FaceGuide(register: false);
    feed(g, 0, times: 3);
    expect(g.step, FaceStep.turn);
    feed(g, 0.5);
    expect(g.step, FaceStep.done);
    expect(FaceVector.similarity(FaceVector.normalize(g.result!), _person(1)), closeTo(1, 1e-4));
  });

  test('đăng ký: phải quay đủ hai bên', () {
    final g = FaceGuide(register: true);
    feed(g, 0, times: 5);
    feed(g, 0.5, times: 10);
    expect(g.step, FaceStep.turnBack);
    feed(g, -0.5);
    expect(g.step, FaceStep.done);
  });

  test('ảnh tĩnh không qua được', () {
    final g = FaceGuide(register: false);
    feed(g, 0, times: 100);
    expect(g.result, isNull);
  });

  test('người khác quay đầu thay thì không được tính', () {
    final g = FaceGuide(register: false);
    feed(g, 0, times: 3);
    feed(g, 0.5, times: 10, person: 2);
    expect(g.result, isNull);
  });

  test('mặt quá xa hoặc có hai người thì không lấy', () {
    final g = FaceGuide(register: false);
    feed(g, 0, times: 5, width: 70);
    expect(g.progress, 0);
    expect(g.hint, 'Đưa máy lại gần hơn');
    feed(g, 0, times: 2);
    g.add(
      FaceReading(faces: [_face(0), _face(0, x: 100)], width: 480, height: 640),
      now + const Duration(milliseconds: 150),
    );
    expect(g.progress, 0);
    expect(g.hint, 'Chỉ để một khuôn mặt trong khung');
  });

  test('mặt nằm ngoài khung oval thì không lấy', () {
    final g = FaceGuide(register: false);
    g.add(
      FaceReading(faces: [_face(0)], width: 480, height: 640, vector: _person(1)),
      const Duration(milliseconds: 150),
      centered: false,
    );
    expect(g.progress, 0);
    expect(g.hint, 'Đưa mặt vào giữa khung');
  });

  test('khung oval cố định: chỉ nhận khi mặt ở giữa, lệch bên nào cũng như nhau', () {
    // Màn hình Pixel 8, khung hình 480x640.
    bool inside(double x, double y) => isInsideOval(
          faceX: x,
          faceY: y,
          frameWidth: 480,
          frameHeight: 640,
          screenWidth: 412,
          screenHeight: 915,
          ovalWidth: 313,
          ovalHeight: 413,
          ovalCenterY: 402.6,
        );
    expect(inside(240, 290), isTrue);
    expect(inside(210, 290), isTrue);
    expect(inside(270, 290), isTrue);
    expect(inside(180, 290), isFalse);
    expect(inside(300, 290), isFalse);
    expect(inside(240, 120), isFalse);
    expect(inside(240, 480), isFalse);
  });
}
