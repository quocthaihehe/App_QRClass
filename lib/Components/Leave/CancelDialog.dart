import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

/// Hỏi lại trước khi rút hoặc xóa đơn, trả true nếu đồng ý
Future<bool> showCancelDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  AppColors c = context.colors;
  bool? agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title, style: AppText.display(20, c.text)),
      content: Text(
        message,
        style: AppText.body(14, c.muted, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Giữ lại', style: AppText.body(14, c.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action, style: AppText.body(14, c.danger, weight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return agreed == true;
}
