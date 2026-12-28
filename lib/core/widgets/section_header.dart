import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Tiêu đề của một phần, bên phải có thể có chữ bấm được (ví dụ "Xem tuần").
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  final String title;
  final String? action; // chữ bấm được
  final VoidCallback? onAction; // việc cần làm khi bấm

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(child: Text(title, style: AppText.display(18, c.text))),
        if (action != null)
          Pressable(
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Text(action!, style: AppText.body(14, c.accent, weight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }
}
