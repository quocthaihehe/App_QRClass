import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/StatusChip.dart';

class ScanSuccessCard extends StatelessWidget {
  ScanSuccessCard({super.key, required this.record, required this.onDone});

  final AttendanceModel record;
  final void Function() onDone;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    bool onTime = record.status == AttendanceStatus.present;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(color: ScanColors.frame, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Đã có mặt', style: AppText.display(24, ScanColors.text)),
              Spacer(),
              StatusChip(
                label: onTime ? 'Đúng giờ' : 'Đi trễ',
                tone: onTime ? ChipTone.success : ChipTone.warning,
              ),
            ],
          ),
          SizedBox(height: 10),
          Text(hms(record.checkedAt), style: AppText.mono(30, c.accent, weight: FontWeight.w600)),
          SizedBox(height: 8),
          Text('${record.courseName} · ${record.room}', style: AppText.body(14, ScanColors.muted)),
          SizedBox(height: 18),
          AppButton(label: 'Xong', onTap: onDone),
        ],
      ),
    );
  }
}
