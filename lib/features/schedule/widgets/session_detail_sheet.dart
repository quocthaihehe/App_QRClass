import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../leave/widgets/leave_form_sheet.dart';

/// Mở bảng chi tiết của một buổi học.
Future<void> showSessionDetail(BuildContext context, ClassSession session, AppUser user) async {
  // Bảng trả về true khi người dùng bấm nút ở cuối bảng
  final pressed = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _SessionDetail(session: session, user: user),
  );
  if (pressed != true || !context.mounted) return;
  if (user.isStudent) {
    showLeaveFormSheet(context, initial: session); // sinh viên: viết đơn nghỉ
  } else {
    context.push('/session/${session.id}/attendees'); // giảng viên: xem danh sách
  }
}

class _SessionDetail extends StatelessWidget {
  const _SessionDetail({required this.session, required this.user});

  final ClassSession session;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUpcoming = session.isUpcoming(DateTime.now());
    final day = '${weekdayLong[session.start.weekday - 1]}, ${dmy(session.start)}';
    final time = '${hm(session.start)} - ${hm(session.end)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min, // bảng chỉ cao vừa đủ
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tên môn và mã môn
          Text(session.courseName, style: AppText.display(24, c.text, height: 1.15)),
          const SizedBox(height: 4),
          Text(session.courseCode, style: AppText.mono(13, c.muted)),
          const SizedBox(height: 18),

          // Thời gian, phòng, giảng viên
          _row(c, Icons.schedule_rounded, '$day · $time'),
          _row(c, Icons.meeting_room_outlined, 'Phòng ${session.room}'),
          _row(c, Icons.person_outline_rounded, 'GV ${session.lecturerName}'),
          const SizedBox(height: 14),

          // Sinh viên chỉ xin nghỉ được khi buổi học chưa bắt đầu
          if (user.isStudent && isUpcoming)
            AppButton(
              label: 'Xin nghỉ buổi này',
              icon: Icons.edit_note_rounded,
              onTap: () => Navigator.pop(context, true),
            ),
          // Giảng viên xem danh sách khi buổi học đã bắt đầu
          if (!user.isStudent && !isUpcoming)
            AppButton(
              label: 'Xem danh sách điểm danh',
              icon: Icons.groups_2_outlined,
              onTap: () => Navigator.pop(context, true),
            ),
        ],
      ),
    );
  }

  /// Một dòng thông tin có biểu tượng phía trước.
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
