import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/StatusChip.dart';

class StudentRowCard extends StatelessWidget {
  StudentRowCard({
    super.key,
    required this.row,
    required this.hasSurprise,
    required this.onTap,
  });

  final AttendeeRow row;

  final bool hasSurprise;
  final void Function() onTap;

  String getSubtitle() {
    AttendanceModel? record = row.record;
    if (record == null) return '';
    if (record.isEdited) return 'Sửa bởi ${record.editedByName} · ${hms(record.editedAt!)}';
    return 'Quét lúc ${hms(record.checkedAt)}';
  }

  Widget nameRow(AppColors c) {
    return Row(
      children: [
        Flexible(
          child: Text(
            row.student.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(15, c.text, weight: FontWeight.w600),
          ),
        ),
        if (row.isJustArrived)
          Container(
            margin: EdgeInsets.only(left: 6),
            child: StatusChip(label: 'Vừa quét', tone: ChipTone.accent),
          ),
      ],
    );
  }

  Widget surpriseRow(AppColors c) {
    IconData icon = Icons.hourglass_bottom_rounded;
    String text = 'Chưa xác thực mặt';
    Color color = c.warning;
    if (row.isVerified) {
      icon = Icons.verified_user_rounded;
      text = 'Xác thực mặt · ${hms(row.surpriseResponse!.verifiedAt)}';
      color = c.success;
    }
    return Container(
      margin: EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Icon(icon, size: 13, color: color),
          SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(11, color, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: row.isJustArrived ? Border.all(color: c.accent, width: 1.5) : null,
      ),
      child: AppCard(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
              child: Text(row.student.initials, style: AppText.display(13, c.accent)),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  nameRow(c),
                  SizedBox(height: 2),
                  Text(row.student.code, style: AppText.mono(12, c.muted)),
                  if (getSubtitle() != '')
                    Container(
                      margin: EdgeInsets.only(top: 2),
                      child: Text(
                        getSubtitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(11, c.muted),
                      ),
                    ),
                  if (hasSurprise) surpriseRow(c),
                ],
              ),
            ),
            SizedBox(width: 8),
            StatusChip(label: statusLabel(row.status), tone: statusTone(row.status)),
          ],
        ),
      ),
    );
  }
}
