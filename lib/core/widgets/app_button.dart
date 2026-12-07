import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum AppButtonKind { primary, secondary, danger, ink }

class AppButton extends StatelessWidget {
  const AppButton({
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
    final c = context.colors;
    final (Color bg, Color fg) = switch (kind) {
      AppButtonKind.primary => (c.accent, c.onAccent),
      AppButtonKind.secondary => (c.card, c.text),
      AppButtonKind.danger => (c.danger.withValues(alpha: 0.14), c.danger),
      AppButtonKind.ink => (c.ink, AppColors.onInk),
    };
    final enabled = onTap != null && !loading;
    return Pressable(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? bg : bg.withValues(alpha: 0.5),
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
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            else if (icon != null) ...[
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 8),
            ],
            if (!loading)
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(16, fg, weight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
