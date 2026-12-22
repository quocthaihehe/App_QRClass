import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/qr_logo.dart';
import '../../../core/widgets/round_icon_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../../schedule/widgets/session_detail_sheet.dart';
import '../../surprise/viewmodel/active_surprise_viewmodel.dart';
import '../../surprise/widgets/surprise_banner.dart';
import '../viewmodel/home_viewmodel.dart';
import '../viewmodel/notifications_viewmodel.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/ongoing_card.dart';
import '../widgets/session_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (ctx) => HomeViewModel(
            user: user,
            schedule: ctx.read<ScheduleRepository>(),
            attendance: ctx.read<AttendanceRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          lazy: false,
          create: (ctx) => NotificationsViewModel(
            user: user,
            leaves: ctx.read<LeaveRepository>(),
            surpriseChecks: ctx.read<SurpriseCheckRepository>(),
            auth: ctx.read<AuthRepository>(),
            face: ctx.read<FaceRepository>(),
          ),
        ),
      ],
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
    final surprise = context.watch<ActiveSurpriseViewModel?>()?.check;
    String buttonLabel = '';
    String? subLabel;
    if (on != null) {
      if (isStudent) {
        final done = vm.statuses[on.id]?.isAttended ?? false;
        buttonLabel = done ? 'Đã điểm danh, xem lại' : 'Quét mã của lớp';
        subLabel = done ? 'Bạn đã có mặt' : null;
      } else {
        buttonLabel = 'Mở mã QR của lớp';
        final count = vm.counts[on.id];
        subLabel = count == null ? null : '${count.attended}/${count.roster} có mặt';
      }
    }

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: () => Future.wait([vm.load(), context.read<NotificationsViewModel>().load()]),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
            children: [
              Row(
                children: [
                  const QrLogo(),
                  const Spacer(),
                  const _BellButton(),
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
              if (vm.hasData && vm.loadError != null)
                StaleNotice(message: vm.loadError!, onRetry: vm.load),
              if (surprise != null) ...[
                SurpriseBanner(
                  check: surprise,
                  onVerify: () => context.push('/surprise/${surprise.id}'),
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
              else if (!vm.hasData)
                LoadErrorView(message: vm.loadError ?? '', onRetry: vm.load)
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
                        ? studentChip(s, vm.statuses[s.id], now)
                        : lecturerChip(s, vm.counts[s.id], now),
                    onTap: () => showSessionDetail(context, s, user),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton();

  @override
  Widget build(BuildContext context) {
    final waiting = context.select<NotificationsViewModel, bool>((n) => n.needsAction);
    return RoundIconButton(
      icon: Icons.notifications_none_rounded,
      label: waiting ? 'Thông báo, có việc cần xử lý' : 'Thông báo',
      badge: waiting,
      onTap: () => showNotificationSheet(context, context.read<NotificationsViewModel>()),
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
              child: Container(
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
