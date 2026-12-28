import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../viewmodel/history_viewmodel.dart';

/// Lịch sử điểm danh của sinh viên.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => HistoryViewModel(user, context.read(), context.read()),
      child: const _HistoryView(),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HistoryViewModel>();
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const BackCircleButton(),
            const SizedBox(height: 18),
            Text('Lịch sử điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
            const SizedBox(height: 18),

            // Ba ô thống kê
            Row(
              spacing: 10,
              children: [
                _stat(c, vm.presentCount, 'Đúng giờ', c.success),
                _stat(c, vm.lateCount, 'Đi trễ', c.warning),
                _stat(c, vm.approvedLeaves, 'Nghỉ phép', c.accent),
              ],
            ),
            const SizedBox(height: 20),

            // Danh sách các lần điểm danh
            if (vm.loading)
              const LoadingView()
            else if (vm.error != null)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Không tải được lịch sử',
                message: vm.error,
              )
            else if (vm.records.isEmpty)
              const EmptyState(
                icon: Icons.history_rounded,
                title: 'Chưa có lần điểm danh nào',
                message: 'Các buổi bạn đã có mặt sẽ được ghi lại ở đây.',
              )
            else
              for (final record in vm.records) ...[
                _RecordTile(record: record),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  /// Một ô thống kê: con số lớn và tên bên dưới.
  Widget _stat(AppColors c, int value, String label, Color color) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: AppText.display(30, color, weight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label, style: AppText.body(13, c.muted)),
          ],
        ),
      ),
    );
  }
}

/// Một lần điểm danh.
class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final session = record.session;
    final day = '${weekdayLong[session.start.weekday - 1]}, ${dmy(session.start)}';
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          // Tên môn, ngày và phòng
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.courseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(16, c.text, weight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text('$day · ${session.room}', style: AppText.body(13, c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Đúng giờ hay trễ, và giờ điểm danh
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(
                label: record.isLate ? 'Đi trễ' : 'Đúng giờ',
                tone: record.isLate ? ChipTone.warning : ChipTone.success,
              ),
              const SizedBox(height: 5),
              Text(hms(record.checkedAt), style: AppText.mono(12, c.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
