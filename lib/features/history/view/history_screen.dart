import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/round_icon_button.dart';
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
        child: RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Quay lại',
                    onTap: () => context.pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Lịch sử điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
              const SizedBox(height: 18),
              if (vm.hasData) ...[
                if (vm.loadError != null) StaleNotice(message: vm.loadError!, onRetry: vm.load),
                Row(
                  children: [
                    _Stat(value: vm.count(AttendanceStatus.present), label: 'Đúng giờ', color: c.success),
                    const SizedBox(width: 8),
                    _Stat(value: vm.count(AttendanceStatus.late), label: 'Đi trễ', color: c.warning),
                    const SizedBox(width: 8),
                    _Stat(value: vm.count(AttendanceStatus.excused), label: 'Có phép', color: c.accent),
                    const SizedBox(width: 8),
                    _Stat(value: vm.count(AttendanceStatus.absent), label: 'Vắng', color: c.danger),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              if (vm.loading)
                const LoadingView()
              else if (!vm.hasData)
                LoadErrorView(message: vm.loadError ?? '', onRetry: vm.load)
              else if (vm.records.isEmpty)
                const EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Chưa có lần điểm danh nào',
                  message: 'Kết quả từng buổi, kể cả buổi vắng, sẽ hiện ở đây.',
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
                              tone: r.status.tone,
                            ),
                            if (r.isEdited || r.isAttended) ...[
                              const SizedBox(height: 5),
                              Text(
                                r.isEdited ? 'GV sửa · ${hm(r.editedAt!)}' : hms(r.checkedAt),
                                style: AppText.mono(12, c.muted),
                              ),
                            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: AppText.display(26, color, weight: FontWeight.w800, spacing: -0.03)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, style: AppText.body(13, c.muted)),
            ),
          ],
        ),
      ),
    );
  }
}
