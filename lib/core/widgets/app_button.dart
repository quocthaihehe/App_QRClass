import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Kiểu nút: chính (màu nhấn), phụ (màu thẻ), nguy hiểm (đỏ).
enum AppButtonKind { primary, secondary, danger }

/// Nút lớn, rộng hết chiều ngang.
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

  final String label; // chữ trên nút
  final VoidCallback? onTap; // null thì nút mờ đi và không bấm được
  final IconData? icon; // biểu tượng trước chữ
  final AppButtonKind kind;
  final double height;
  final bool loading; // đang xử lý thì hiện vòng xoay thay cho chữ

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    // Chọn màu nền và màu chữ theo kiểu nút
    Color background = c.accent;
    Color foreground = c.onAccent;
    if (kind == AppButtonKind.secondary) {
      background = c.card;
      foreground = c.text;
    } else if (kind == AppButtonKind.danger) {
      background = c.danger.withValues(alpha: 0.14);
      foreground = c.danger;
    }

    final enabled = onTap != null && !loading; // đang xử lý thì không cho bấm tiếp
    return Pressable(
      onTap: enabled ? onTap : null,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? background : background.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: loading ? _spinner(foreground) : _content(foreground),
      ),
    );
  }

  /// Vòng xoay nhỏ.
  Widget _spinner(Color color) {
    return SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }

  /// Biểu tượng và chữ.
  Widget _content(Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis, // chữ quá dài thì hiện dấu ...
            style: AppText.body(16, color, weight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
