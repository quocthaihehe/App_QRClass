import 'package:flutter/material.dart';

import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import 'BracketPainter.dart';

class ScanFrame extends StatelessWidget {
  ScanFrame({
    super.key,
    required this.camera,
    required this.verifying,
    required this.success,
  });

  final Widget? camera;
  final bool verifying;
  final bool success;

  Widget waitingCover(AppColors c) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: ScanColors.frame.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(36),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(strokeWidth: 3.5, color: c.accent),
          ),
          SizedBox(height: 14),
          Text(
            'Đang xác thực',
            style: AppText.body(15, ScanColors.text, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    double size = Parameter.width * 0.77;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: ScanColors.frame, borderRadius: BorderRadius.circular(36)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (camera != null) Positioned.fill(child: camera!),
          if (camera == null)
            Icon(
              success ? Icons.check_rounded : Icons.qr_code_2_rounded,
              size: 140,
              color: success ? c.accent : ScanColors.muted,
            ),
          IgnorePointer(
            child: CustomPaint(
              size: Size(size, size),
              painter: BracketPainter(success ? c.accent : ScanColors.text),
            ),
          ),
          if (verifying) waitingCover(c),
        ],
      ),
    );
  }
}
