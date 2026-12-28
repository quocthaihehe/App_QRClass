import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/leave_repository.dart';

/// Mở bảng thông báo từ dưới lên.
void showNotificationSheet(BuildContext context, AppUser user) {
  final leaves = context.read<LeaveRepository>().all(); // tải danh sách đơn
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true, // hiện đè lên cả thanh điều hướng
    isScrollControlled: true,
    builder: (_) => _NotificationSheet(user: user, leaves: leaves),
  );
}

/// Thông báo được tạo từ đơn nghỉ:
/// sinh viên thấy đơn đã có kết quả, giảng viên thấy đơn đang chờ duyệt.
class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({required this.user, required this.leaves});

  final AppUser user;
  final Future<List<LeaveRequest>> leaves;

  /// Câu thông báo của một đơn.
  String _message(LeaveRequest leave) {
    final day = dm(leave.sessionStart);
    if (!user.isStudent) {
      return '${leave.studentName} xin nghỉ buổi ${leave.courseName} ngày $day.';
    }
    final result = leave.isApproved ? 'đã được duyệt' : 'bị từ chối';
    return 'Đơn nghỉ môn ${leave.courseName} ngày $day $result.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      // Bảng cao tối đa 70% màn hình
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: FutureBuilder<List<LeaveRequest>>(
        future: leaves, // chờ tải xong rồi vẽ lại
        builder: (context, snapshot) {
          final all = snapshot.data ?? [];
          // Sinh viên lấy đơn đã xử lý, giảng viên lấy đơn chưa xử lý
          final notes = all.where((l) => l.isPending != user.isStudent).toList();
          return ListView(
            shrinkWrap: true, // chỉ cao vừa đủ nội dung
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text('Thông báo', style: AppText.display(22, c.text)),
              const SizedBox(height: 14),
              if (snapshot.connectionState != ConnectionState.done)
                const LoadingView()
              else if (snapshot.hasError)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Không tải được thông báo',
                  message: '${snapshot.error}',
                )
              else if (notes.isEmpty)
                const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'Chưa có thông báo mới',
                  message: 'Kết quả duyệt đơn nghỉ và yêu cầu mới sẽ hiện ở đây.',
                )
              else
                for (final leave in notes) ...[
                  AppCard(
                    color: c.bg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_message(leave), style: AppText.body(14, c.text, height: 1.4)),
                        const SizedBox(height: 6),
                        // Ngày duyệt; chưa duyệt thì lấy ngày gửi
                        Text(dmy(leave.reviewedAt ?? leave.createdAt),
                            style: AppText.mono(12, c.muted)),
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
