import 'package:flutter/material.dart';

import 'Pressable.dart';
import '../../Utils/Theme/AppColors.dart';

class RoundIconButton extends StatelessWidget {
  RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.background,
    this.foreground,
    this.badge = false,
  });

  RoundIconButton.onDark({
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

  final bool badge;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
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
