import 'package:flutter/material.dart';

import 'Pressable.dart';
import '../../Utils/Theme/AppColors.dart';

class AppCard extends StatelessWidget {
  AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.color,
    this.onTap,
    this.border = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final bool border;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    Container box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: c.line) : null,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Pressable(onTap: onTap, scale: 0.98, child: box);
  }
}
