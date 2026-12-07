import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../leave/widgets/leave_form_sheet.dart';

Future<void> showSessionDetail(BuildContext context, ClassSession s, AppUser user) async {
  final action = await showModalBottomSheet<_Action>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _SessionDetail(session: s, user: user),
  );
  if (!context.mounted || action == null) return;
  switch (action) {
    case _Action.leave:
      await showLeaveFormSheet(context, initial: s);
    case _Action.attendees:
      context.push('/session/${s.id}/attendees');
  }
}

enum _Action { leave, attendees }

class _SessionDetail extends StatelessWidget {
  const _SessionDetail({required this.session, required this.user});

  final ClassSession session;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final isStudent = user.role == UserRole.student;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(session.courseName, style: AppText.display(24, c.text, spacing: -0.01, height: 1.15)),
          const SizedBox(height: 4),
          Text(session.courseCode, style: AppText.mono(13, c.muted)),
          const SizedBox(height: 18),
          _row(c, Icons.schedule_rounded,
              '${weekdayLong[session.start.weekday - 1]}, ${dmy(session.start)} · ${hm(session.start)} - ${hm(session.end)}'),
          _row(c, Icons.meeting_room_outlined, 'Phòng ${session.room}'),
          _row(c, Icons.person_outline_rounded, 'GV ${session.lecturerName}'),
          const SizedBox(height: 14),
          if (isStudent && !session.hasEnded(now))
            AppButton(
              label: 'Xin nghỉ buổi này',
              icon: Icons.edit_note_rounded,
              kind: AppButtonKind.secondary,
              onTap: () => Navigator.of(context).pop(_Action.leave),
            ),
          if (!isStudent && !session.isUpcoming(now))
            AppButton(
              label: 'Xem danh sách điểm danh',
              icon: Icons.groups_2_outlined,
              onTap: () => Navigator.of(context).pop(_Action.attendees),
            ),
        ],
      ),
    );
  }

  Widget _row(AppColors c, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body(15, c.text))),
        ],
      ),
    );
  }
}
