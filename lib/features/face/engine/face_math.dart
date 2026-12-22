import 'dart:math' as math;
import 'dart:typed_data';

/// Phần tính toán của nhận diện khuôn mặt, viết bằng Dart thuần để kiểm thử được mà không cần camera.
///
/// Các bước theo tài liệu của hai model:
/// - BlazeFace short range (Google MediaPipe): tìm khuôn mặt và 6 điểm mốc.
/// - face-reidentification-retail-0095 (Intel): đổi khuôn mặt đã căn thẳng thành 256 số.

/// Một khung hình YUV 4:2:0 từ camera Android, còn nằm theo chiều của cảm biến.
class YuvFrame {
  const YuvFrame({
    required this.width,
    required this.height,
    required this.y,
    required this.u,
    required this.v,
    required this.yStride,
    required this.uvStride,
    required this.uvPixelStride,
  });

  final int width;
  final int height;
  final Uint8List y;
  final Uint8List u;
  final Uint8List v;
  final int yStride;
  final int uvStride;
  final int uvPixelStride;

  /// Kích thước sau khi xoay [turns] lần 90 độ theo chiều kim đồng hồ.
  int uprightWidth(int turns) => turns.isOdd ? height : width;
  int uprightHeight(int turns) => turns.isOdd ? width : height;
}

/// Phép biến đổi affine 2x3: x' = a*x + b*y + c, y' = d*x + e*y + f.
class Affine {
  const Affine(this.a, this.b, this.c, this.d, this.e, this.f);

  final double a, b, c, d, e, f;

  Affine inverse() {
    final det = a * e - b * d;
    final ia = e / det, ib = -b / det, id = -d / det, ie = a / det;
    return Affine(ia, ib, -(ia * c + ib * f), id, ie, -(id * c + ie * f));
  }

  /// Áp [this] trước rồi tới [next].
  Affine then(Affine next) => Affine(
        next.a * a + next.b * d,
        next.a * b + next.b * e,
        next.a * c + next.b * f + next.c,
        next.d * a + next.e * d,
        next.d * b + next.e * e,
        next.d * c + next.e * f + next.f,
      );
}

/// Từ tọa độ ảnh đã đứng thẳng về tọa độ cảm biến.
Affine uprightToSensor(YuvFrame f, int turns) => switch (turns % 4) {
      1 => Affine(0, 1, 0, -1, 0, f.height - 1.0),
      2 => Affine(-1, 0, f.width - 1.0, 0, -1, f.height - 1.0),
      3 => Affine(0, -1, f.width - 1.0, 1, 0, 0),
      _ => const Affine(1, 0, 0, 0, 1, 0),
    };

/// Lấy ô vuông [size] x [size] từ khung hình, ghi thẳng vào [out] dạng RGB trong khoảng -1 đến 1.
/// Chỉ đổi màu đúng số điểm ảnh model cần, không đổi cả khung hình.
void sampleRgb(YuvFrame f, Affine cropToSensor, int size, Float32List out) {
  final m = cropToSensor;
  final maxX = f.width - 1, maxY = f.height - 1;
  var o = 0;
  for (var j = 0; j < size; j++) {
    for (var i = 0; i < size; i++) {
      final x = m.a * i + m.b * j + m.c;
      final y = m.d * i + m.e * j + m.f;
      if (x < 0 || y < 0 || x > maxX || y > maxY) {
        out[o++] = -1;
        out[o++] = -1;
        out[o++] = -1;
        continue;
      }
      final x0 = x.toInt(), y0 = y.toInt();
      final x1 = x0 < maxX ? x0 + 1 : x0, y1 = y0 < maxY ? y0 + 1 : y0;
      final fx = x - x0, fy = y - y0;
      final r0 = y0 * f.yStride, r1 = y1 * f.yStride;
      final top = f.y[r0 + x0] + (f.y[r0 + x1] - f.y[r0 + x0]) * fx;
      final bottom = f.y[r1 + x0] + (f.y[r1 + x1] - f.y[r1 + x0]) * fx;
      final luma = top + (bottom - top) * fy;
      final c = (y0 >> 1) * f.uvStride + (x0 >> 1) * f.uvPixelStride;
      final cb = f.u[c] - 128.0, cr = f.v[c] - 128.0;
      out[o++] = _toUnit(luma + 1.402 * cr);
      out[o++] = _toUnit(luma - 0.344136 * cb - 0.714136 * cr);
      out[o++] = _toUnit(luma + 1.772 * cb);
    }
  }
}

double _toUnit(double v) => (v < 0 ? 0.0 : (v > 255 ? 255.0 : v)) / 127.5 - 1;

/// Khuôn mặt tìm được, tọa độ tính theo ảnh đã đứng thẳng.
class DetectedFace {
  const DetectedFace({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.points,
    required this.score,
  });

  final double left, top, right, bottom;

  /// x, y của: mắt trái, mắt phải, chóp mũi, miệng, tai trái, tai phải (theo phía trong ảnh).
  final List<double> points;
  final double score;

  double get width => right - left;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  /// Ảnh đang đứng thẳng (nghiêng dưới 45 độ). Sai chiều xoay camera thì điều này không đúng.
  bool get isUpright => points[2] - points[0] > (points[3] - points[1]).abs();

  /// Mức quay đầu sang hai bên, khoảng -1 đến 1, 0 là nhìn thẳng:
  /// so khoảng cách từ mũi tới tai mỗi bên, đo dọc theo đường nối hai mắt.
  double get turn {
    final p = points;
    final ex = p[2] - p[0], ey = p[3] - p[1];
    final n = math.sqrt(ex * ex + ey * ey);
    if (n < 1e-6) return 0;
    final toLeft = ((p[4] - p[8]) * ex + (p[5] - p[9]) * ey) / n;
    final toRight = ((p[10] - p[4]) * ex + (p[11] - p[5]) * ey) / n;
    final sum = toLeft + toRight;
    return sum.abs() < 1e-6 ? 0 : ((toLeft - toRight) / sum).clamp(-1.0, 1.0);
  }

  double overlap(DetectedFace o) {
    final w = math.min(right, o.right) - math.max(left, o.left);
    final h = math.min(bottom, o.bottom) - math.max(top, o.top);
    if (w <= 0 || h <= 0) return 0;
    final inter = w * h;
    return inter / (width * (bottom - top) + o.width * (o.bottom - o.top) - inter);
  }
}

class BlazeFace {
  BlazeFace._();

  static const inputSize = 128;
  static const _anchorCount = 896;

  /// Ô neo: lưới 16x16 mỗi ô 2 neo, lưới 8x8 mỗi ô 6 neo.
  static final Float32List _anchors = () {
    final out = Float32List(_anchorCount * 2);
    var o = 0;
    for (final (grid, perCell) in const [(16, 2), (8, 6)]) {
      for (var y = 0; y < grid; y++) {
        for (var x = 0; x < grid; x++) {
          for (var k = 0; k < perCell; k++) {
            out[o++] = (x + 0.5) / grid;
            out[o++] = (y + 0.5) / grid;
          }
        }
      }
    }
    return out;
  }();

  /// Từ ô 128x128 (giữ tỉ lệ, chừa viền đen) về tọa độ ảnh đứng thẳng.
  static Affine cropToUpright(int width, int height) {
    final s = math.max(width, height) / inputSize;
    return Affine(s, 0, (width - inputSize * s) / 2, 0, s, (height - inputSize * s) / 2);
  }

  /// Như [cropToUpright] nhưng tính theo tâm điểm ảnh, dùng khi lấy mẫu để không bị lệch nửa ô.
  static Affine samplingToUpright(int width, int height) {
    final m = cropToUpright(width, height);
    final half = (m.a - 1) / 2;
    return Affine(m.a, 0, m.c + half, 0, m.e, m.f + half);
  }

  /// Đọc kết quả của model, bỏ các khung trùng nhau, xếp theo độ chắc chắn giảm dần.
  static List<DetectedFace> decode(
    Float32List boxes,
    Float32List scores,
    Affine toUpright, {
    double minScore = 0.6,
  }) {
    final minLogit = math.log(minScore / (1 - minScore));
    final found = <DetectedFace>[];
    for (var i = 0; i < _anchorCount; i++) {
      if (scores[i] < minLogit) continue;
      final ax = _anchors[i * 2] * inputSize, ay = _anchors[i * 2 + 1] * inputSize;
      final b = i * 16;
      final cx = boxes[b] + ax, cy = boxes[b + 1] + ay;
      final w = boxes[b + 2] / 2, h = boxes[b + 3] / 2;
      double ux(double x) => toUpright.a * x + toUpright.c;
      double uy(double y) => toUpright.e * y + toUpright.f;
      found.add(DetectedFace(
        left: ux(cx - w),
        top: uy(cy - h),
        right: ux(cx + w),
        bottom: uy(cy + h),
        points: [
          for (var k = 4; k < 16; k += 2) ...[ux(boxes[b + k] + ax), uy(boxes[b + k + 1] + ay)],
        ],
        score: 1 / (1 + math.exp(-scores[i])),
      ));
    }
    found.sort((a, b) => b.score.compareTo(a.score));
    final kept = <DetectedFace>[];
    for (final f in found) {
      if (kept.every((k) => k.overlap(f) < 0.3)) kept.add(f);
    }
    return kept;
  }
}

class FaceVector {
  FaceVector._();

  static const inputSize = 128;
  static const length = 256;

  /// Vị trí chuẩn của mắt trái, mắt phải, mũi, giữa miệng trong khuôn 112x112 của ArcFace.
  static const _template = <double>[
    38.2946, 51.6963, 73.5318, 51.5014, 56.0252, 71.7366, 56.13965, 92.28485, //
  ];

  /// Phép căn khuôn mặt: xoay, phóng to và dời sao cho 4 điểm mốc khớp khuôn chuẩn nhất
  /// (bình phương tối thiểu), rồi đổi sang khung 96x112 mà model của Intel dùng.
  static Affine cropToUpright(List<double> p) {
    var mx = 0.0, my = 0.0, nx = 0.0, ny = 0.0;
    for (var i = 0; i < 8; i += 2) {
      mx += p[i] / 4;
      my += p[i + 1] / 4;
      nx += _template[i] / 4;
      ny += _template[i + 1] / 4;
    }
    var ss = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < 8; i += 2) {
      final x = p[i] - mx, y = p[i + 1] - my;
      final u = _template[i] - nx, v = _template[i + 1] - ny;
      ss += x * x + y * y;
      na += x * u + y * v;
      nb += x * v - y * u;
    }
    final a = na / ss, b = nb / ss;
    const kx = inputSize / 96, ky = inputSize / 112;
    return Affine(
      kx * a,
      -kx * b,
      kx * (nx - (a * mx - b * my)) - 8 * kx,
      ky * b,
      ky * a,
      ky * (ny - (b * mx + a * my)),
    ).inverse();
  }

  /// Đưa vector về độ dài 1.
  static Float32List normalize(List<double> v) {
    var sum = 0.0;
    for (final x in v) {
      sum += x * x;
    }
    final n = math.sqrt(sum);
    final out = Float32List(v.length);
    if (n > 0) {
      for (var i = 0; i < v.length; i++) {
        out[i] = v[i] / n;
      }
    }
    return out;
  }

  static Float32List mean(Iterable<Float32List> vectors) {
    final sum = Float32List(length);
    for (final v in vectors) {
      for (var i = 0; i < length; i++) {
        sum[i] += v[i];
      }
    }
    return normalize(sum);
  }

  /// Độ giống nhau của hai vector đã chuẩn hóa, từ -1 đến 1.
  static double similarity(Float32List a, Float32List b) {
    var dot = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
    }
    return dot;
  }
}
