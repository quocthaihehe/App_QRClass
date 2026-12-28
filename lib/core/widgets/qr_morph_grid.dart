import 'package:flutter/material.dart';

import '../motion/motion.dart';

/// Lưới 7x7 ở màn quét. Lúc chờ có vệt sáng quét qua.
/// Khi [success] đổi sang true: các ô co lại từ tâm, 7 ô còn lại đổi sang màu nhấn
/// và xếp thành dấu tick.
class QrMorphGrid extends StatefulWidget {
  const QrMorphGrid({
    super.key,
    required this.success,
    required this.baseColor,
    required this.accent,
    this.cell = 26,
    this.gap = 5,
  });

  final bool success; // đã điểm danh thành công chưa
  final Color baseColor; // màu ô bình thường
  final Color accent; // màu dấu tick
  final double cell; // cạnh một ô
  final double gap; // khoảng cách giữa các ô

  @override
  State<QrMorphGrid> createState() => _QrMorphGridState();
}

class _QrMorphGridState extends State<QrMorphGrid> with TickerProviderStateMixin {
  static const int _n = 7; // số hàng và số cột
  static const int _totalMs = 900; // hiệu ứng dấu tick dài bao lâu
  // Các ô tạo thành dấu tick, viết dạng cột: hàng
  static const Map<int, int> _tick = {0: 3, 1: 4, 2: 5, 3: 4, 4: 3, 5: 2, 6: 1};

  // Vệt sáng quét lên xuống, lặp lại mãi
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  // Hiệu ứng xếp thành dấu tick, chạy một lần
  late final AnimationController _win =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs));

  /// Flutter gọi hàm này khi [success] thay đổi.
  @override
  void didUpdateWidget(QrMorphGrid old) {
    super.didUpdateWidget(old);
    if (widget.success && !old.success) {
      _win.forward(from: 0); // bắt đầu vẽ dấu tick
    } else if (!widget.success && old.success) {
      _win.value = 0; // quay lại trạng thái chờ
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _win.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_idle, _win]),
      builder: (context, _) {
        final t = _win.value * _totalMs; // đã chạy bao nhiêu mili giây
        final sweep = _idle.value * (_n + 2) - 1; // vệt sáng đang ở hàng nào
        final rows = <Widget>[];
        for (var r = 0; r < _n; r++) {
          final cells = <Widget>[];
          for (var c = 0; c < _n; c++) {
            cells.add(_cellAt(r, c, t, sweep));
            if (c < _n - 1) cells.add(SizedBox(width: widget.gap));
          }
          rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
          if (r < _n - 1) rows.add(SizedBox(height: widget.gap));
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }

  /// Vẽ ô ở hàng [r], cột [c].
  Widget _cellAt(int r, int c, double t, double sweep) {
    final isTick = _tick[c] == r;
    double scale = 1;
    Color color;

    if (!widget.success && _win.value == 0) {
      // Đang chờ: ô càng gần vệt sáng thì càng rõ
      final intensity = (1 - (r - sweep).abs() / 1.6).clamp(0.0, 1.0).toDouble();
      color = widget.baseColor.withValues(alpha: 0.10 + 0.30 * intensity);
    } else {
      final base = widget.baseColor.withValues(alpha: 0.10);
      if (isTick) {
        // Ô thuộc dấu tick: lần lượt đổi sang màu nhấn từ trái qua phải
        final q = ((t - (220 + c * 50)) / 260).clamp(0.0, 1.0).toDouble();
        color = Color.lerp(base, widget.accent, Curves.easeOut.transform(q))!;
        scale = 0.8 + 0.2 * Motion.spring.transform(q);
      } else {
        // Ô còn lại: thu nhỏ rồi biến mất, ô gần tâm biến mất trước
        final d = [(r - 3).abs(), (c - 3).abs()].reduce((a, b) => a > b ? a : b);
        final p = ((t - d * 32) / Motion.qrCell.inMilliseconds).clamp(0.0, 1.0).toDouble();
        scale = 1 - Curves.easeInCubic.transform(p);
        color = base;
      }
    }

    return SizedBox(
      width: widget.cell,
      height: widget.cell,
      child: Transform.scale(
        scale: scale < 0 ? 0 : scale,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}
