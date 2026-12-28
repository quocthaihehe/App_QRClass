import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';

/// Thẻ nền bo góc, dùng để gom một nhóm nội dung.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.color,
    this.onTap,
  });

  final Widget child; // nội dung bên trong
  final EdgeInsetsGeometry padding; // khoảng cách từ viền vào nội dung
  final double radius; // độ bo góc
  final Color? color; // màu nền, bỏ trống thì dùng màu thẻ mặc định
  final VoidCallback? onTap; // có thì thẻ bấm được

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? context.colors.card,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );
  }
}
