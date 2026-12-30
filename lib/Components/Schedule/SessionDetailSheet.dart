import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../Models/SessionModel.dart';
import '../../Models/UserModel.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Leave/LeaveFormSheet.dart';

Future<void> showSessionDetail(BuildContext context, SessionModel session, UserModel user) async {
  bool? pressed = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => SessionDetailSheet(session: session, isStudent: user.isStudent),
  );
  if (pressed != true || !context.mounted) return;
  if (user.isStudent) {
    showLeaveFormSheet(context, initial: session);
  } else {
    context.push('/session/${session.id}/attendees');
  }
}

class SessionDetailSheet extends StatelessWidget {
  SessionDetailSheet({super.key, required this.session, required this.isStudent});

  final SessionModel session;
  final bool isStudent;

  Widget infoRow(AppColors c, IconData icon, String text) {
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.muted),
          SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(15, c.text))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    DateTime now = DateTime.now();
    String day = '${weekdayName(session.start)}, ${dmy(session.start)}';
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(session.courseName, style: AppText.display(24, c.text, spacing: -0.01, height: 1.15)),
          SizedBox(height: 4),
          Text(session.courseCode, style: AppText.mono(13, c.muted)),
          SizedBox(height: 18),
          infoRow(c, Icons.schedule_rounded, '$day · ${hm(session.start)} - ${hm(session.end)}'),
          infoRow(c, Icons.meeting_room_outlined, 'Phòng ${session.room}'),
          infoRow(c, Icons.person_outline_rounded, 'GV ${session.lecturerName}'),
          SizedBox(height: 14),
          if (isStudent && !session.hasEnded(now))
            AppButton(
              label: 'Xin nghỉ buổi này',
              icon: Icons.edit_note_rounded,
              kind: AppButtonKind.secondary,
              onTap: () => Navigator.of(context).pop(true),
            ),
          if (!isStudent && !session.isUpcoming(now))
            AppButton(
              label: 'Xem danh sách điểm danh',
              icon: Icons.groups_2_outlined,
              onTap: () => Navigator.of(context).pop(true),
            ),
        ],
      ),
    );
  }
}
