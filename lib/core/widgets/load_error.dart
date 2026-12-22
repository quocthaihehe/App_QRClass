import 'package:flutter/material.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';
import 'empty_state.dart';

/// Chưa tải được lần nào: nói rõ lý do và cho thử lại.
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        EmptyState(icon: Icons.cloud_off_rounded, title: 'Chưa tải được dữ liệu', message: message),
        AppButton(
          label: 'Thử lại',
          icon: Icons.refresh_rounded,
          kind: AppButtonKind.secondary,
          height: 48,
          onTap: onRetry,
        ),
      ],
    );
  }
}

/// Đang hiện dữ liệu cũ vì lần tải gần nhất bị lỗi. Chạm để tải lại.
class StaleNotice extends StatelessWidget {
  const StaleNotice({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Pressable(
        onTap: onRetry,
        scale: 0.98,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: c.warning.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, size: 18, color: c.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đang xem dữ liệu cũ. $message',
                  style: AppText.body(13, c.text, height: 1.35),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.refresh_rounded, size: 18, color: c.text),
            ],
          ),
        ),
      ),
    );
  }
}
