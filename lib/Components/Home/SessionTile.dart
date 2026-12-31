import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Models/SessionCountModel.dart';
import '../../Models/SessionModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/StatusChip.dart';

class SessionTile extends StatelessWidget {
  SessionTile({
    super.key,
    required this.session,
    required this.isStudent,
    required this.status,
    required this.count,
    required this.onTap,
  });

  final SessionModel session;
  final bool isStudent;
  final AttendanceStatus? status;
  final SessionCountModel? count;
  final void Function() onTap;

  Widget studentChip(DateTime now) {
    if (status != null) {
      return StatusChip(label: statusLabel(status!), tone: statusTone(status!));
    }
    if (session.isOngoing(now)) {
      return StatusChip(label: 'Chưa điểm danh', tone: ChipTone.warning);
    }
    // Buổi đã qua mà không có trạng thái là do giảng viên không mở điểm danh
    if (session.hasEnded(now)) return StatusChip(label: 'Không điểm danh');
    return StatusChip(label: 'Sắp tới');
  }

  Widget lecturerChip(DateTime now) {
    if (session.isUpcoming(now) || count == null) return StatusChip(label: 'Sắp tới');
    return StatusChip(
      label: '${count!.attended}/${count!.roster}',
      tone: session.isOngoing(now) ? ChipTone.accent : ChipTone.neutral,
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    DateTime now = DateTime.now();
    Color textColor = session.hasEnded(now) ? c.muted : c.text;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hm(session.start),
                  style: AppText.mono(14, textColor, weight: FontWeight.w600),
                ),
                SizedBox(height: 2),
                Text(hm(session.end), style: AppText.mono(12, c.muted)),
              ],
            ),
          ),
          Container(width: 1, height: 36, color: c.line),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.courseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(16, textColor, weight: FontWeight.w600),
                ),
                SizedBox(height: 3),
                Text('Phòng ${session.room}', style: AppText.body(13, c.muted)),
              ],
            ),
          ),
          SizedBox(width: 8),
          isStudent ? studentChip(now) : lecturerChip(now),
        ],
      ),
    );
  }
}
