import 'package:flutter/material.dart';

import 'Pressable.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import 'AppButton.dart';
import 'EmptyState.dart';

class LoadErrorView extends StatelessWidget {
  LoadErrorView({super.key, required this.message, required this.onRetry});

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

class StaleNotice extends StatelessWidget {
  StaleNotice({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: 14),
      child: Pressable(
        onTap: onRetry,
        scale: 0.98,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: c.warning.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, size: 18, color: c.warning),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đang xem dữ liệu cũ. $message',
                  style: AppText.body(13, c.text, height: 1.35),
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.refresh_rounded, size: 18, color: c.text),
            ],
          ),
        ),
      ),
    );
  }
}
