import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../data/models/app_user.dart';
import '../../home/widgets/session_tile.dart';
import '../viewmodel/schedule_viewmodel.dart';
import '../viewmodel/session_status.dart';
import '../widgets/session_detail_sheet.dart';

/// Lịch học theo tuần.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ScheduleViewModel(
        user,
        context.read(),
        SessionStatus(user, context.read(), context.read()),
        context.read(),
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
    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            const BackCircleButton(),
            const SizedBox(height: 18),
            Text('Lịch học', style: AppText.display(32, c.text, spacing: -0.02)),
            const SizedBox(height: 14),

            // Nút chuyển tuần và khoảng ngày đang xem
            Row(
              children: [
                RoundButton(icon: Icons.chevron_left_rounded, onTap: () => vm.shiftWeek(-1)),
                const SizedBox(width: 8),
                RoundButton(icon: Icons.chevron_right_rounded, onTap: () => vm.shiftWeek(1)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '${dm(vm.weekStart)} - ${dm(vm.weekEnd)}',
                    style: AppText.mono(14, c.text, weight: FontWeight.w600),
                  ),
                ),
                if (!vm.isThisWeek) PillButton(label: 'Tuần này', onTap: vm.goToThisWeek),
              ],
            ),
            const SizedBox(height: 20),

            // Lỗi kết nối, nếu có
            if (vm.error != null) ...[
              Text(vm.error!, style: AppText.body(13, c.danger)),
              const SizedBox(height: 10),
            ],

            // Các ngày có lớp trong tuần
            if (vm.loading)
              const LoadingView()
            else if (vm.days.isEmpty)
              const EmptyState(
                icon: Icons.event_available_outlined,
                title: 'Tuần này không có lớp',
                message: 'Dùng hai nút mũi tên để xem tuần khác.',
              )
            else
              for (final day in vm.days.keys) ...[
                _DayLabel(day: day),
                const SizedBox(height: 10),
                for (final session in vm.days[day]!) ...[
                  SessionTile(
                    session: session,
                    chip: vm.status.chip(session),
                    onTap: () => showSessionDetail(context, session, vm.user),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

/// Tiêu đề của một ngày, ví dụ "Thứ hai 28/12 Hôm nay".
class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isToday = sameDay(day, DateTime.now());
    return Row(
      spacing: 8,
      children: [
        Text(
          weekdayLong[day.weekday - 1],
          style: AppText.display(17, isToday ? c.accent : c.text),
        ),
        Text(dm(day), style: AppText.mono(13, c.muted)),
        if (isToday) Text('Hôm nay', style: AppText.body(12, c.accent, weight: FontWeight.w600)),
      ],
    );
  }
}
