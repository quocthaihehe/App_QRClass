import 'package:flutter/material.dart';

import '../../Models/LeaveModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/AppCard.dart';
import '../Common/StatusChip.dart';
import 'EvidenceImage.dart';
import 'ViewDocumentButton.dart';

class LeaveCard extends StatelessWidget {
  LeaveCard({
    super.key,
    required this.leave,
    required this.isStudent,
    required this.busy,
    required this.onView,
    required this.onApprove,
    required this.onReject,
    required this.onCancel,
  });

  final LeaveModel leave;
  final bool isStudent;
  final bool busy;
  final void Function() onView;
  final void Function() onApprove;
  final void Function() onReject;
  final void Function() onCancel;

  Widget statusChip() {
    if (leave.status == LeaveStatus.approved) {
      return StatusChip(label: 'Đã duyệt', tone: ChipTone.success);
    }
    if (leave.status == LeaveStatus.rejected) {
      return StatusChip(label: 'Từ chối', tone: ChipTone.danger);
    }
    return StatusChip(label: 'Chờ duyệt', tone: ChipTone.warning);
  }

  Widget title(AppColors c) {
    TextStyle style = AppText.display(16, c.text, weight: FontWeight.w600);
    if (isStudent) return Text(leave.courseName, style: style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(leave.studentName, style: style),
        SizedBox(height: 2),
        Text(leave.courseName, style: AppText.body(14, c.muted)),
      ],
    );
  }

  Widget photoRow(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: 12),
      child: Row(
        children: [
          for (int i = 0; i < leave.attachments.length; i++)
            Container(
              margin: EdgeInsets.only(right: 10),
              child: EvidenceThumb(
                path: leave.attachments[i],
                size: 64,
                onServer: true,
                onTap: () => showEvidenceViewer(context, leave.attachments, i, onServer: true),
              ),
            ),
        ],
      ),
    );
  }

  Widget noteBox(AppColors c) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 10),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
      child: Text('GV: ${leave.note}', style: AppText.body(13, c.muted, height: 1.4)),
    );
  }

  Widget studentButton() {
    return AppButton(
      label: 'Rút đơn',
      height: 46,
      kind: AppButtonKind.danger,
      loading: busy,
      onTap: onCancel,
    );
  }

  Widget lecturerButtons() {
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: 'Từ chối',
            height: 46,
            kind: AppButtonKind.danger,
            onTap: busy ? null : onReject,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: AppButton(label: 'Duyệt', height: 46, loading: busy, onTap: onApprove),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    String day = '${weekdayName(leave.sessionStart).toLowerCase()}, ${dm(leave.sessionStart)}';
    return AppCard(
      padding: EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: title(c)),
              SizedBox(width: 10),
              statusChip(),
            ],
          ),
          SizedBox(height: 10),
          Text('Buổi $day · ${hm(leave.sessionStart)}', style: AppText.mono(12, c.muted)),
          SizedBox(height: 10),
          Text(leave.reason, style: AppText.body(14, c.text, height: 1.4)),
          if (leave.attachments.isNotEmpty) photoRow(context),
          if (!leave.isPending && leave.note != '') noteBox(c),
          SizedBox(height: 4),
          ViewDocumentButton(onTap: onView),
          if (leave.isPending) isStudent ? studentButton() : lecturerButtons(),
        ],
      ),
    );
  }
}
