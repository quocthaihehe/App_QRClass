import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/history_viewmodel.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => HistoryViewModel(
        user: user,
        attendance: ctx.read<AttendanceRepository>(),
        leaves: ctx.read<LeaveRepository>(),
      ),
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
            Row(
              children: [
                Pressable(
                  onTap: () => context.pop(),
                  scale: 0.9,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: Icon(Icons.arrow_back_rounded, color: c.text, size: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Lịch sử điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
            const SizedBox(height: 18),
            Row(
              children: [
                _Stat(value: vm.presentCount, label: 'Đúng giờ', color: c.success),
                const SizedBox(width: 10),
                _Stat(value: vm.lateCount, label: 'Đi trễ', color: c.warning),
                const SizedBox(width: 10),
                _Stat(value: vm.approvedLeaves, label: 'Nghỉ phép', color: c.accent),
              ],
            ),
            const SizedBox(height: 20),
            if (vm.loading)
              const SizedBox(height: 120)
            else if (vm.records.isEmpty)
              const EmptyState(
                icon: Icons.history_rounded,
                title: 'Chưa có lần điểm danh nào',
                message: 'Các buổi bạn đã có mặt sẽ được ghi lại ở đây.',
              )
            else
              for (final r in vm.records) ...[
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.courseName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(16, c.text, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${weekdayLong[r.sessionStart.weekday - 1]}, ${dmy(r.sessionStart)} · ${r.room}',
                              style: AppText.body(13, c.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StatusChip(
                            label: r.status.label,
                            tone: switch (r.status) {
                              AttendanceStatus.present => ChipTone.success,
                              AttendanceStatus.late => ChipTone.warning,
                              AttendanceStatus.excused => ChipTone.accent,
                              AttendanceStatus.absent => ChipTone.danger,
                            },
                          ),
                          const SizedBox(height: 5),
                          Text(
                            r.isEdited ? 'GV sửa · ${hms(r.editedAt!)}' : hms(r.checkedAt),
                            style: AppText.mono(12, c.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: AppText.display(30, color, weight: FontWeight.w800, spacing: -0.03)),
            const SizedBox(height: 2),
            Text(label, style: AppText.body(13, c.muted)),
          ],
        ),
      ),
    );
  }
}
