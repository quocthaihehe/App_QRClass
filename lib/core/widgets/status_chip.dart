import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Ý nghĩa của nhãn, dùng để chọn màu.
enum ChipTone { success, warning, danger, neutral, accent }

/// Nhãn nhỏ bo tròn, ví dụ "Có mặt", "Vắng", "Chờ duyệt".
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, this.tone = ChipTone.neutral});

  final String label;
  final ChipTone tone;

  /// Chọn màu theo ý nghĩa.
  Color _color(AppColors c) {
    switch (tone) {
      case ChipTone.success:
        return c.success; // xanh lá
      case ChipTone.warning:
        return c.warning; // vàng
      case ChipTone.danger:
        return c.danger; // đỏ
      case ChipTone.accent:
        return c.accent; // màu nhấn
      case ChipTone.neutral:
        return c.muted; // xám
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(context.colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14), // nền là màu chữ nhưng rất nhạt
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: AppText.body(12, color, weight: FontWeight.w600)),
    );
  }
}
