import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../Services/Attendance/SessionQrService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/CountdownRing.dart';

class OpenCard extends StatelessWidget {
  OpenCard({super.key, required this.qrService});

  final SessionQrService qrService;

  Widget qrImage() {
    double size = Parameter.width * 0.62;
    if (qrService.ticket == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: CircularProgressIndicator(strokeWidth: 3)),
      );
    }
    return RepaintBoundary(
      child: QrImageView(
        data: qrService.ticket!.token,
        size: size,
        backgroundColor: ScanColors.qrPaper,
        semanticsLabel: 'Mã QR điểm danh',
      ),
    );
  }

  Widget countdown(AppColors c, int left) {
    int slotSeconds = 20;
    if (qrService.ticket != null) {
      slotSeconds = qrService.ticket!.slotSeconds;
    }
    return Row(
      children: [
        CountdownRing(
          progress: left / slotSeconds,
          color: c.accent,
          track: ScanColors.qrInk.withValues(alpha: 0.08),
          size: 46,
          stroke: 5,
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mmss(Duration(seconds: left)),
                style: AppText.mono(22, ScanColors.qrInk, weight: FontWeight.w600),
              ),
              Text(
                'Mã dự phòng, tự đổi mỗi $slotSeconds giây',
                style: AppText.body(13, ScanColors.qrInk.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(color: ScanColors.qrPaper, borderRadius: BorderRadius.circular(36)),
      child: Column(
        children: [
          qrImage(),
          SizedBox(height: 8),
          ValueListenableBuilder<int>(
            valueListenable: qrService.secondsLeft,
            builder: (context, left, child) => countdown(c, left),
          ),
        ],
      ),
    );
  }
}
