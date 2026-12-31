import 'package:flutter/material.dart';

import '../../Models/TeachingLeaveModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/AppCard.dart';
import 'ViewDocumentButton.dart';

class TeachingLeaveCard extends StatelessWidget {
  TeachingLeaveCard({
    super.key,
    required this.leave,
    required this.busy,
    required this.onView,
    required this.onDelete,
  });

  final TeachingLeaveModel leave;
  final bool busy;
  final void Function() onView;
  final void Function() onDelete;

  Widget timeRow(AppColors c, String label, DateTime start, DateTime end, String room) {
    return Container(
      margin: EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.body(13, c.muted)),
          SizedBox(height: 2),
          Text(
            '${weekdayName(start)}, ${dmy(start)} · ${hm(start)} - ${hm(end)} · $room',
            style: AppText.body(14, c.text, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(leave.courseName, style: AppText.display(16, c.text, weight: FontWeight.w600)),
          timeRow(c, 'Buổi nghỉ', leave.sessionStart, leave.sessionEnd, leave.room),
          timeRow(c, 'Buổi dạy bù', leave.makeupStart, leave.makeupEnd, leave.makeupRoom),
          SizedBox(height: 10),
          Text(leave.reason, style: AppText.body(14, c.text, height: 1.4)),
          SizedBox(height: 4),
          ViewDocumentButton(onTap: onView),
          AppButton(
            label: 'Xóa đơn',
            height: 46,
            kind: AppButtonKind.danger,
            loading: busy,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}
