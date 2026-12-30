import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

/// Nhắc sinh viên đăng ký khuôn mặt, trả true nếu bấm "Đăng ký ngay"
Future<bool> showNeedFaceDialog(BuildContext context, String message) async {
  Color accent = context.colors.accent;
  bool? agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: ScanColors.frame,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Chưa đăng ký khuôn mặt', style: AppText.display(20, ScanColors.text)),
      content: Text(message, style: AppText.body(14, ScanColors.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Để sau', style: AppText.body(14, ScanColors.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('Đăng ký ngay', style: AppText.body(14, accent, weight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return agreed == true;
}
