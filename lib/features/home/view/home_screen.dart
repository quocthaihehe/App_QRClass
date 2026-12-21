import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/qr_logo.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';
import '../../schedule/widgets/session_detail_sheet.dart';
import '../viewmodel/home_viewmodel.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/ongoing_card.dart';
import '../widgets/session_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => HomeViewModel(
        user: user,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
        surpriseChecks: ctx.read<SurpriseCheckRepository>(),
      ),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    final c = context.colors;
    final user = vm.user;
    final now = DateTime.now();
    final isStudent = user.role == UserRole.student;

    final list = vm.isToday
        ? vm.sessions.where((s) => !s.hasEnded(now) && s.id != vm.ongoing?.id).toList()
        : vm.sessions;

    final on = vm.ongoing;
    String buttonLabel = '';
    String? subLabel;
    if (on != null) {
      if (isStudent) {
        final done = vm.checkedIn[on.id] ?? false;
        buttonLabel = done ? 'Đã điểm danh, xem lại' : 'Quét mã của lớp';
        subLabel = done ? 'Bạn đã có mặt' : null;
      } else {
        buttonLabel = 'Mở mã QR của lớp';
        subLabel = '${vm.counts[on.id] ?? 0}/${vm.rosterSize} có mặt';
      }
    }

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
          children: [
            Row(
              children: [
                const QrLogo(),
                const Spacer(),
                Pressable(
                  onTap: () => showNotificationSheet(context, user),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: Icon(Icons.notifications_none_rounded, color: c.text, size: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'Chào ${user.firstName}',
              style: AppText.display(32, c.text, spacing: -0.02),
            ),
            const SizedBox(height: 4),
            Text(
              '${weekdayLong[now.weekday - 1]}, ${dm(now)}',
              style: AppText.body(15, c.muted),
            ),
            const SizedBox(height: 18),
            _DayStrip(vm: vm),
            const SizedBox(height: 20),
            if (isStudent && vm.activeSurprise != null) ...[
              _SurpriseBanner(
                check: vm.activeSurprise!,
                onVerify: () => context.push('/surprise/${vm.activeSurprise!.id}'),
              ),
              const SizedBox(height: 16),
            ],
            if (on != null) ...[
              OngoingCard(
                session: on,
                buttonLabel: buttonLabel,
                subLabel: subLabel,
                onPrimary: () => context.go('/qr'),
              ),
              const SizedBox(height: 26),
            ],
            SectionHeader(
              title: vm.isToday ? 'Còn lại hôm nay' : 'Lịch ngày ${dm(vm.selectedDay)}',
              action: 'Xem tuần',
              onAction: () => context.go('/schedule'),
            ),
            const SizedBox(height: 12),
            if (vm.loading)
              const SizedBox(height: 80)
            else if (list.isEmpty)
              EmptyState(
                icon: Icons.free_breakfast_outlined,
                title: vm.isToday ? 'Hết lớp rồi' : 'Ngày này không có lớp',
                message: vm.isToday ? 'Không còn buổi nào trong hôm nay.' : null,
              )
            else
              for (final s in list) ...[
                SessionTile(
                  session: s,
                  dim: s.hasEnded(now),
                  chip: isStudent
                      ? studentChip(s, vm.checkedIn[s.id] ?? false, now)
                      : lecturerChip(s, vm.counts[s.id] ?? 0, vm.rosterSize, now),
                  onTap: () => showSessionDetail(context, s, user),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final days = vm.weekDays;
    final today = dateOnly(DateTime.now());
    return Row(
      children: [
        for (var i = 0; i < days.length; i++) ...[
          Expanded(
            child: Pressable(
              onTap: () => vm.selectDay(days[i]),
              scale: 0.92,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                height: 64,
                decoration: BoxDecoration(
                  color: sameDay(days[i], vm.selectedDay) ? c.accent : c.card,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Builder(builder: (context) {
                  final selected = sameDay(days[i], vm.selectedDay);
                  final fg = selected ? c.onAccent : c.text;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        weekdayShort[i],
                        style: AppText.body(12, selected ? c.onAccent.withValues(alpha: 0.75) : c.muted),
                      ),
                      const SizedBox(height: 3),
                      Text('${days[i].day}', style: AppText.display(18, fg)),
                      const SizedBox(height: 3),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: sameDay(days[i], today)
                              ? (selected ? c.onAccent : c.accent)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
          if (i < days.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _SurpriseBanner extends StatelessWidget {
  const _SurpriseBanner({required this.check, required this.onVerify});

  final SurpriseCheck check;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clock = context.read<Clock>();
    return ValueListenableBuilder<DateTime>(
      valueListenable: clock.now,
      builder: (context, now, _) {
        if (!check.isActive(now)) return const SizedBox.shrink();
        final left = check.secondsLeft(now);
        return AppCard(
          padding: const EdgeInsets.all(18),
          radius: 24,
          border: true,
          onTap: onVerify,
          child: Row(
            children: [
              CountdownRing(
                progress: left / check.durationSeconds,
                color: c.warning,
                track: c.line,
                size: 52,
                stroke: 5,
                child: Text(
                  '$left',
                  style: AppText.mono(13, c.text, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Điểm danh bất ngờ · ${check.courseCode}',
                      style: AppText.display(16, c.text, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Chạm để xác thực khuôn mặt trong ${left}s',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Xác thực',
                  style: AppText.body(12, c.onAccent, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
