import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/StatusChip.dart';

class HistoryCard extends StatelessWidget {
  HistoryCard({super.key, required this.record});

  final AttendanceModel record;

  String timeText() {
    if (record.isEdited) return 'GV sửa · ${hm(record.editedAt!)}';
    if (record.isAttended) return hms(record.checkedAt);
    return '';
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(16, c.text, weight: FontWeight.w600),
                  ),
                  SizedBox(height: 3),
                  Text(
                    '${weekdayName(record.sessionStart)}, ${dmy(record.sessionStart)} · ${record.room}',
                    style: AppText.body(13, c.muted),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusChip(label: statusLabel(record.status), tone: statusTone(record.status)),
                if (timeText() != '')
                  Container(
                    margin: EdgeInsets.only(top: 5),
                    child: Text(timeText(), style: AppText.mono(12, c.muted)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
