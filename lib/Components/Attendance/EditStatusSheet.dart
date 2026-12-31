import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';
import '../Common/StatusChip.dart';

/// Bảng sửa trạng thái của một sinh viên. Trả trạng thái vừa chọn, đóng lại thì trả null
Future<AttendanceStatus?> showEditStatusSheet(BuildContext context, AttendeeRow row) {
  return showModalBottomSheet<AttendanceStatus>(
    context: context,
    useRootNavigator: true,
    builder: (context) => EditStatusSheet(row: row),
  );
}

class EditStatusSheet extends StatelessWidget {
  EditStatusSheet({super.key, required this.row});

  final AttendeeRow row;

  String getEditText() {
    AttendanceModel? record = row.record;
    if (record == null || !record.isEdited) return '';
    String time = '${hms(record.editedAt!)} · ${dm(record.editedAt!)}';
    return 'Sửa gần nhất bởi ${record.editedByName} lúc $time';
  }

  Widget statusButton(BuildContext context, AttendanceStatus status, IconData icon, Color color) {
    AppColors c = context.colors;
    bool isSelected = row.status == status;
    return Expanded(
      child: Pressable(
        onTap: () => Navigator.of(context).pop(status),
        scale: 0.95,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.16) : c.bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? color : c.line,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? color : c.muted, size: 22),
              SizedBox(height: 6),
              Text(
                statusLabel(status),
                style: AppText.body(13, isSelected ? color : c.text, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.student.name, style: AppText.display(20, c.text)),
                    SizedBox(height: 2),
                    Text(row.student.code, style: AppText.mono(13, c.muted)),
                  ],
                ),
              ),
              StatusChip(label: statusLabel(row.status), tone: statusTone(row.status)),
            ],
          ),
          if (getEditText() != '')
            Container(
              margin: EdgeInsets.only(top: 10),
              child: Text(getEditText(), style: AppText.body(12, c.muted)),
            ),
          SizedBox(height: 18),
          Text(
            'Chạm để đổi trạng thái',
            style: AppText.body(13, c.muted, weight: FontWeight.w600),
          ),
          SizedBox(height: 10),
          Row(
            children: [
              statusButton(
                context,
                AttendanceStatus.present,
                Icons.check_circle_outline_rounded,
                c.success,
              ),
              SizedBox(width: 8),
              statusButton(context, AttendanceStatus.absent, Icons.cancel_outlined, c.danger),
              SizedBox(width: 8),
              statusButton(
                context,
                AttendanceStatus.excused,
                Icons.assignment_turned_in_outlined,
                c.accent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
