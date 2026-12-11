import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

typedef _Note = ({String title, String time, String? route});

Future<void> showNotificationSheet(BuildContext context, AppUser user) {
  final leaves = context.read<LeaveRepository>();
  final surpriseChecks = context.read<SurpriseCheckRepository>();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _NotificationSheet(
      user: user,
      leaves: leaves,
      surpriseChecks: surpriseChecks,
    ),
  );
}

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({
    required this.user,
    required this.leaves,
    required this.surpriseChecks,
  });

  final AppUser user;
  final LeaveRepository leaves;
  final SurpriseCheckRepository surpriseChecks;

  Future<List<_Note>> _load() async {
    final notes = <_Note>[];
    if (user.role == UserRole.student) {
      final active = await surpriseChecks.activeForStudent(user, DateTime.now());
      if (active != null) {
        notes.add((
          title:
              'Điểm danh bất ngờ: ${active.courseName} (còn ${active.secondsLeft(DateTime.now())}s để xác thực mặt).',
          time: 'Chạm để xác thực ngay',
          route: '/surprise/${active.id}',
        ));
      }
      final list = await leaves.forStudent(user.id);
      for (final l in list.where((e) => e.status != LeaveStatus.pending)) {
        notes.add((
          title:
              'Đơn nghỉ môn ${l.courseName} ngày ${dm(l.sessionStart)} ${l.status == LeaveStatus.approved ? 'đã được duyệt' : 'bị từ chối'}.',
          time: dmy(l.reviewedAt ?? l.createdAt),
          route: null,
        ));
      }
      return notes;
    }
    final surprises = await surpriseChecks.forLecturer(user.id);
    for (final s in surprises.take(3)) {
      notes.add((
        title:
            'Điểm danh bất ngờ ${s.courseName}: ${s.responses.length} sinh viên đã xác thực mặt.',
        time: hms(s.createdAt),
        route: '/session/${s.sessionId}/attendees',
      ));
    }
    final list = await leaves.forLecturer(user.id);
    for (final l in list.where((e) => e.status == LeaveStatus.pending)) {
      notes.add((
        title: '${l.studentName} xin nghỉ buổi ${l.courseName} ngày ${dm(l.sessionStart)}.',
        time: dmy(l.createdAt),
        route: null,
      ));
    }
    return notes;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: FutureBuilder<List<_Note>>(
        future: _load(),
        builder: (context, snap) {
          final notes = snap.data ?? const <_Note>[];
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text('Thông báo', style: AppText.display(22, c.text)),
              const SizedBox(height: 14),
              if (snap.connectionState != ConnectionState.done)
                const SizedBox(height: 80)
              else if (notes.isEmpty)
                const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'Chưa có thông báo mới',
                  message: 'Kết quả duyệt đơn nghỉ và điểm danh bất ngờ sẽ hiện ở đây.',
                )
              else
                for (final n in notes) ...[
                  AppCard(
                    color: c.bg,
                    onTap: n.route == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            context.push(n.route!);
                          },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.title, style: AppText.body(14, c.text, height: 1.4)),
                        const SizedBox(height: 6),
                        Text(
                          n.time,
                          style: AppText.mono(
                            12,
                            n.route != null ? c.accent : c.muted,
                            weight: n.route != null ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }
}
