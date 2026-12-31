import 'package:flutter/material.dart';

import '../../Services/Attendance/ScanService.dart';
import '../../Utils/ErrorInfo.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';

class ScanErrorCard extends StatelessWidget {
  ScanErrorCard({super.key, required this.scanService});

  final ScanService scanService;

  Widget title(AppColors c, ErrorInfo info) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: c.danger.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(info.icon, color: c.danger, size: 22),
        ),
        SizedBox(width: 12),
        Expanded(child: Text(info.title, style: AppText.display(20, ScanColors.text))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    ErrorInfo info = scanService.errorInfo;
    bool canRetryFace = scanService.canRetryFace;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(color: ScanColors.frame, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(c, info),
          SizedBox(height: 10),
          Text(info.message, style: AppText.body(14, ScanColors.muted, height: 1.45)),
          SizedBox(height: 8),
          Text(
            'Mã lỗi: ${scanService.errorCode}',
            style: AppText.mono(11, ScanColors.muted.withValues(alpha: 0.7)),
          ),
          SizedBox(height: 18),
          if (canRetryFace)
            Container(
              margin: EdgeInsets.only(bottom: 10),
              child: AppButton(
                label: 'Chụp lại khuôn mặt',
                icon: Icons.face_rounded,
                onTap: scanService.retryFace,
              ),
            ),
          AppButton(
            label: info.action,
            icon: info.retryable ? Icons.qr_code_scanner_rounded : null,
            kind: info.retryable && !canRetryFace ? AppButtonKind.primary : AppButtonKind.secondary,
            onTap: scanService.reset,
          ),
        ],
      ),
    );
  }
}
