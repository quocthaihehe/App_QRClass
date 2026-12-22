import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';

/// Nút tròn chỉ có biểu tượng. [label] để trình đọc màn hình đọc lên.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.background,
    this.foreground,
    this.badge = false,
  });

  /// Nút quay lại trên nền tối của màn quét và màn khuôn mặt.
  const RoundIconButton.onDark({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  })  : background = ScanColors.frame,
        foreground = ScanColors.text,
        badge = false;

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? background;
  final Color? foreground;

  /// Chấm nhỏ báo có việc cần xem.
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      label: label,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: background ?? c.card, shape: BoxShape.circle),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, color: foreground ?? c.text, size: 22),
            if (badge)
              Positioned(
                top: 10,
                right: 11,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: background ?? c.card, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
