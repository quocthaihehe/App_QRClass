import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/CountdownRing.dart';

class SummaryCard extends StatelessWidget {
  SummaryCard({super.key, required this.service});

  final AttendeesService service;

  Widget countBox(AppColors c, String label, AttendanceStatus status, Color color) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              '${service.count(status)}',
              style: AppText.display(17, color, weight: FontWeight.w800),
            ),
            SizedBox(height: 1),
            Text(label, style: AppText.body(11, c.muted, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    int total = service.rows.length;
    double progress = 0;
    if (total > 0) progress = service.attendedCount / total;
    return AppCard(
      padding: EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              CountdownRing(
                progress: progress,
                color: c.accent,
                track: c.line,
                size: 56,
                stroke: 6,
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${service.attendedCount}/$total có mặt',
                      style: AppText.display(22, c.text, weight: FontWeight.w800),
                    ),
                    Text(
                      'Chạm sinh viên để sửa nhanh · Cập nhật trực tiếp',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14),
          Row(
            children: [
              countBox(c, 'Có mặt', AttendanceStatus.present, c.success),
              SizedBox(width: 8),
              countBox(c, 'Trễ', AttendanceStatus.late, c.warning),
              SizedBox(width: 8),
              countBox(c, 'Có phép', AttendanceStatus.excused, c.accent),
              SizedBox(width: 8),
              countBox(c, 'Vắng', AttendanceStatus.absent, c.danger),
            ],
          ),
        ],
      ),
    );
  }
}
