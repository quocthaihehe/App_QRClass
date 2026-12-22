import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/round_icon_button.dart';
import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';
import '../../home/widgets/session_tile.dart';
import '../viewmodel/schedule_viewmodel.dart';
import '../widgets/session_detail_sheet.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ScheduleViewModel(
        user: user,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
      ),
      child: const _ScheduleView(),
    );
  }
}

class _ScheduleView extends StatelessWidget {
  const _ScheduleView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScheduleViewModel>();
    final c = context.colors;
    final now = DateTime.now();
    final isStudent = vm.user.role == UserRole.student;

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
            children: [
              Text('Lịch học', style: AppText.display(32, c.text, spacing: -0.02)),
              const SizedBox(height: 14),
              Row(
                children: [
                  RoundIconButton(
                    icon: Icons.chevron_left_rounded,
                    label: 'Tuần trước',
                    onTap: () => vm.shiftWeek(-1),
                  ),
                  const SizedBox(width: 8),
                  RoundIconButton(
                    icon: Icons.chevron_right_rounded,
                    label: 'Tuần sau',
                    onTap: () => vm.shiftWeek(1),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${dm(vm.weekStart)} - ${dm(vm.weekEnd)}',
                      style: AppText.mono(14, c.text, weight: FontWeight.w600),
                    ),
                  ),
                  if (!vm.isThisWeek)
                    Pressable(
                      onTap: vm.goToThisWeek,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: c.soft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Tuần này',
                          style: AppText.body(13, c.accent, weight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (vm.hasData && vm.loadError != null)
                StaleNotice(message: vm.loadError!, onRetry: vm.load),
              if (vm.loading)
                const LoadingView()
              else if (!vm.hasData)
                LoadErrorView(message: vm.loadError ?? '', onRetry: vm.load)
              else if (vm.days.isEmpty)
                const EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'Tuần này không có lớp',
                  message: 'Dùng hai nút mũi tên để xem tuần khác.',
                )
              else
                for (final entry in vm.days) ...[
                  _DayLabel(day: entry.key),
                  const SizedBox(height: 10),
                  for (final s in entry.value) ...[
                    SessionTile(
                      session: s,
                      dim: s.hasEnded(now),
                      chip: isStudent
                          ? studentChip(s, vm.statuses[s.id], now)
                          : lecturerChip(s, vm.counts[s.id], now),
                      onTap: () => showSessionDetail(context, s, vm.user),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = sameDay(day, DateTime.now());
    return Row(
      children: [
        Text(
          weekdayLong[day.weekday - 1],
          style: AppText.display(17, today ? c.accent : c.text),
        ),
        const SizedBox(width: 8),
        Text(dm(day), style: AppText.mono(13, c.muted)),
        if (today) ...[
          const SizedBox(width: 8),
          Text('Hôm nay', style: AppText.body(12, c.accent, weight: FontWeight.w600)),
        ],
      ],
    );
  }
}
