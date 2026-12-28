import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';

/// Làm cho [child] bấm được: nhấn xuống thì thu nhỏ nhẹ, kèm rung ngắn.
/// Nếu [onTap] là null thì chỉ hiển thị, không bấm được.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.96});

  final Widget child;
  final VoidCallback? onTap; // việc cần làm khi bấm
  final double scale; // thu nhỏ còn bao nhiêu khi nhấn

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false; // ngón tay đang nhấn hay không

  void _setDown(bool value) => setState(() => _down = value);

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque, // chạm vào khoảng trống bên trong cũng tính
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      onTap: () {
        HapticFeedback.selectionClick(); // rung nhẹ
        widget.onTap!();
      },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Motion.press,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
