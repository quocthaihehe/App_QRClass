import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

typedef _Note = ({String title, String time});

Future<void> showNotificationSheet(BuildContext context, AppUser user) {
  final leaves = context.read<LeaveRepository>();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _NotificationSheet(user: user, leaves: leaves),
  );
}

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({required this.user, required this.leaves});

  final AppUser user;
  final LeaveRepository leaves;

  Future<List<_Note>> _load() async {
    if (user.role == UserRole.student) {
      final list = await leaves.forStudent(user.id);
      return [
        for (final l in list.where((e) => e.status != LeaveStatus.pending))
          (
            title:
                'Đơn nghỉ môn ${l.courseName} ngày ${dm(l.sessionStart)} ${l.status == LeaveStatus.approved ? 'đã được duyệt' : 'bị từ chối'}.',
            time: dmy(l.reviewedAt ?? l.createdAt),
          ),
      ];
    }
    final list = await leaves.forLecturer(user.id);
    return [
      for (final l in list.where((e) => e.status == LeaveStatus.pending))
        (
          title: '${l.studentName} xin nghỉ buổi ${l.courseName} ngày ${dm(l.sessionStart)}.',
          time: dmy(l.createdAt),
        ),
    ];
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
                  message: 'Kết quả duyệt đơn nghỉ và yêu cầu mới sẽ hiện ở đây.',
                )
              else
                for (final n in notes) ...[
                  AppCard(
                    color: c.bg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.title, style: AppText.body(14, c.text, height: 1.4)),
                        const SizedBox(height: 6),
                        Text(n.time, style: AppText.mono(12, c.muted)),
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
