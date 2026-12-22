import 'dart:math' as math;
import 'dart:typed_data';

import 'face_math.dart';

/// Kết quả phân tích một khung hình.
class FaceReading {
  const FaceReading({
    required this.faces,
    required this.width,
    required this.height,
    this.vector,
    this.brightness = 128,
  });

  final List<DetectedFace> faces;

  /// Kích thước ảnh đã đứng thẳng.
  final int width;
  final int height;

  /// Chỉ có khi trong ảnh có đúng một khuôn mặt.
  final Float32List? vector;

  /// Độ sáng trung bình của vùng mặt, 0 đến 255.
  final double brightness;
}

enum FaceStep { front, turn, turnBack, done }

/// Dẫn người dùng qua các bước chụp và quyết định lấy khung hình nào.
///
/// Điểm danh: nhìn thẳng 3 khung, rồi quay đầu sang một bên.
/// Đăng ký: nhìn thẳng 5 khung, quay sang một bên, rồi quay sang bên kia.
/// Yêu cầu quay đầu để ảnh in hay ảnh trên màn hình khác không qua được.
class FaceGuide {
  FaceGuide({required this.register}) : _need = register ? 5 : 3;

  final bool register;
  final int _need;

  /// Quay đầu dưới mức này coi là nhìn thẳng, trên mức kia coi là đã quay.
  static const frontTurn = 0.25;
  static const sideTurn = 0.42;

  /// Hai khung liên tiếp phải giống nhau từ mức này, nếu không coi như đã đổi người.
  static const samePerson = 0.45;
  static const samePersonTurned = 0.38;

  static const _gap = Duration(milliseconds: 120);
  static const _lostLimit = Duration(milliseconds: 1200);

  final List<Float32List> _front = [];
  FaceStep step = FaceStep.front;
  String hint = 'Đưa khuôn mặt vào khung';
  double _firstSide = 0;
  DetectedFace? _last;
  Duration _lastSeen = Duration.zero;
  Duration _lastTaken = -_gap;

  /// Vector trung bình của các khung nhìn thẳng, có khi [step] là done.
  Float32List? result;

  /// Phần đã xong, 0 đến 1.
  double get progress {
    final total = _need + (register ? 2 : 1);
    final turns = switch (step) {
      FaceStep.front => 0,
      FaceStep.turn => 0,
      FaceStep.turnBack => 1,
      FaceStep.done => register ? 2 : 1,
    };
    return (_front.length + turns) / total;
  }

  void _restart() {
    _front.clear();
    step = FaceStep.front;
    _firstSide = 0;
    _last = null;
  }

  /// [at] là thời gian tính từ lúc mở camera, [centered] là mặt đang nằm giữa khung oval.
  void add(FaceReading r, Duration at, {bool centered = true}) {
    if (step == FaceStep.done) return;
    if (r.faces.length != 1 || r.vector == null) {
      if (r.faces.length > 1) {
        // Có người thứ hai: làm lại từ đầu, tránh ghép mặt người này với động tác người kia.
        _restart();
        hint = 'Chỉ để một khuôn mặt trong khung';
      } else {
        if (at - _lastSeen > _lostLimit) _restart();
        hint = 'Đưa khuôn mặt vào khung';
      }
      return;
    }
    final face = r.faces.single;
    final jumped = _last != null && face.overlap(_last!) < 0.1;
    _lastSeen = at;
    _last = face;
    if (jumped) {
      _restart();
      return;
    }

    final short = math.min(r.width, r.height);
    if (face.width < math.max(80, short * 0.2)) {
      hint = 'Đưa máy lại gần hơn';
      return;
    }
    if (face.width > short * 0.85) {
      hint = 'Đưa máy ra xa một chút';
      return;
    }
    if (r.brightness < 45) {
      hint = 'Chỗ này hơi tối, tìm nơi sáng hơn';
      return;
    }

    final turn = face.turn;
    if (step == FaceStep.front) {
      if (!centered) {
        hint = 'Đưa mặt vào giữa khung';
        return;
      }
      if (turn.abs() > frontTurn) {
        hint = 'Nhìn thẳng vào camera';
        return;
      }
      hint = 'Giữ yên, nhìn thẳng vào camera';
      if (at - _lastTaken < _gap) return;
      _lastTaken = at;
      final v = r.vector!;
      if (_front.isNotEmpty && FaceVector.similarity(FaceVector.mean(_front), v) < samePerson) {
        _front.clear();
      }
      _front.add(v);
      if (_front.length >= _need) {
        step = FaceStep.turn;
        hint = 'Quay đầu từ từ sang một bên';
      }
      return;
    }

    hint = step == FaceStep.turn ? 'Quay đầu từ từ sang một bên' : 'Giờ quay sang bên còn lại';
    if (turn.abs() < sideTurn) return;
    if (step == FaceStep.turnBack && turn.sign == _firstSide) return;
    if (FaceVector.similarity(FaceVector.mean(_front), r.vector!) < samePersonTurned) return;
    if (register && step == FaceStep.turn) {
      _firstSide = turn.sign;
      step = FaceStep.turnBack;
      hint = 'Giờ quay sang bên còn lại';
      return;
    }
    result = FaceVector.mean(_front);
    step = FaceStep.done;
    hint = 'Xong';
  }
}
