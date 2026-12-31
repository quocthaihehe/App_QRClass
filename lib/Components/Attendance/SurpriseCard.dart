import 'package:flutter/material.dart';

import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/AppCard.dart';
import 'SurpriseRing.dart';

class SurpriseCard extends StatelessWidget {
  SurpriseCard({super.key, required this.service, required this.onSend});

  final AttendeesService service;
  final void Function() onSend;

  String getText() {
    if (service.surpriseCheck == null) {
      return 'Yêu cầu cả lớp xác thực khuôn mặt trong 60 giây';
    }
    String result = '${service.surpriseCheck!.verifiedCount}/${service.rows.length}';
    if (service.isSurpriseActive) return '$result sinh viên đã xác thực mặt';
    return 'Đợt gần nhất: $result đã xác thực';
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    bool active = service.isSurpriseActive;
    String buttonLabel = 'Gửi giữa giờ (60s)';
    if (!service.inClass) buttonLabel = 'Chỉ gửi được trong giờ học';
    if (active) buttonLabel = 'Đang chờ sinh viên xác thực';

    return AppCard(
      padding: EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.bolt_rounded, color: c.accent, size: 22),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Điểm danh bất ngờ',
                      style: AppText.display(16, c.text, weight: FontWeight.w700),
                    ),
                    Text(getText(), style: AppText.body(13, c.muted)),
                  ],
                ),
              ),
              if (active)
                SurpriseRing(
                  secondsLeft: service.surpriseLeft,
                  durationSeconds: service.surpriseCheck!.durationSeconds,
                ),
            ],
          ),
          SizedBox(height: 12),
          AppButton(
            label: buttonLabel,
            icon: Icons.notifications_active_outlined,
            height: 44,
            onTap: active || !service.inClass ? null : onSend,
          ),
        ],
      ),
    );
  }
}
