import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Thông báo hiện khi danh sách trống hoặc không tải được dữ liệu.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message});

  final IconData icon;
  final String title;
  final String? message; // dòng giải thích, có thể bỏ trống

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Biểu tượng trong ô vuông bo góc
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.soft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: c.accent, size: 26),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: AppText.display(17, c.text)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppText.body(14, c.muted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// Vòng xoay khi đang tải dữ liệu.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 3, color: c.accent),
        ),
      ),
    );
  }
}
