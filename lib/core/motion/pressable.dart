import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Nhấn xuống thì thu nhỏ nhẹ ngay lập tức (không chạy animation), kèm rung ngắn.
/// Nếu [onTap] null thì chỉ hiển thị [child]. Trình đọc màn hình coi đây là một nút.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.96,
    this.haptic = true,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;

  /// Tên nút cho trình đọc màn hình, cần khi [child] không có chữ.
  final String? label;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: () {
          if (widget.haptic) HapticFeedback.selectionClick();
          widget.onTap!();
        },
        child: Transform.scale(
          scale: _down ? widget.scale : 1,
          child: widget.child,
        ),
      ),
    );
  }
}
