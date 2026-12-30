import 'package:flutter/material.dart';

import 'Pressable.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

enum AppButtonKind { primary, secondary, danger, ink }

class AppButton extends StatelessWidget {
  AppButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.kind = AppButtonKind.primary,
    this.height = 54,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final AppButtonKind kind;
  final double height;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    Color background = c.accent;
    Color textColor = c.onAccent;
    if (kind == AppButtonKind.secondary) {
      background = c.card;
      textColor = c.text;
    }
    if (kind == AppButtonKind.danger) {
      background = c.danger.withValues(alpha: 0.14);
      textColor = c.danger;
    }
    if (kind == AppButtonKind.ink) {
      background = c.ink;
      textColor = AppColors.onInk;
    }

    bool enabled = onTap != null && !loading;
    if (!enabled) {
      background = background.withValues(alpha: 0.5);
    }
    return Pressable(
      onTap: enabled ? onTap : null,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: textColor),
              )
            else if (icon != null) ...[
              Icon(icon, size: 20, color: textColor),
              SizedBox(width: 8),
            ],
            if (!loading)
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(16, textColor, weight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
