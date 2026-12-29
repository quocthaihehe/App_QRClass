import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/qr_logo.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/tab_back.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../schedule/viewmodel/session_status.dart';
import '../../schedule/widgets/session_detail_sheet.dart';
import '../viewmodel/home_viewmodel.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/ongoing_card.dart';
import '../widgets/session_tile.dart';

/// Trang chủ: buổi đang diễn ra và lịch trong ngày.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    // Tạo ViewModel. context.read() lấy các repository đã khai báo ở app.dart
    return ChangeNotifierProvider(
      create: (context) => HomeViewModel(
        user,
        context.read(),
        SessionStatus(user, context.read(), context.read()),
        context.read(),
      ),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>(); // dữ liệu đổi thì vẽ lại
    final c = context.colors;
    final user = vm.user;
    final now = DateTime.now();
    final ongoing = vm.ongoing;

    // Hôm nay chỉ hiện các buổi chưa kết thúc; buổi đang học đã có thẻ riêng ở trên
    var list = vm.sessions;
    if (vm.isToday) {
      list = list.where((s) => !s.hasEnded(now) && s.id != ongoing?.id).toList();
    }

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
          children: [
            // Nút quay lại (chỉ khi vừa từ thẻ khác sang), logo và nút chuông thông báo
            Row(
              children: [
                if (TabBack.of(context) != null) ...[
                  const BackCircleButton(),
                  const SizedBox(width: 12),
                ],
                const QrLogo(),
                const Spacer(),
                RoundButton(
                  icon: Icons.notifications_none_rounded,
                  onTap: () => showNotificationSheet(context, user),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Lời chào và ngày hôm nay
            Text('Chào ${user.firstName}', style: AppText.display(32, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text('${weekdayLong[now.weekday - 1]}, ${dm(now)}', style: AppText.body(15, c.muted)),
            const SizedBox(height: 18),

            // Dải 7 ngày trong tuần
            _DayStrip(vm: vm),
            const SizedBox(height: 20),

            // Thẻ buổi học đang diễn ra
            if (ongoing != null) ...[
              _ongoingCard(context, vm, ongoing),
              const SizedBox(height: 26),
            ],

            // Danh sách buổi học
            SectionHeader(
              title: vm.isToday ? 'Còn lại hôm nay' : 'Lịch ngày ${dm(vm.selectedDay)}',
              action: 'Xem tuần',
              onAction: () => context.go('/schedule'),
            ),
            const SizedBox(height: 12),
            if (vm.error != null) ...[
              Text(vm.error!, style: AppText.body(13, c.danger)),
              const SizedBox(height: 10),
            ],
            if (vm.loading)
              const LoadingView()
            else if (list.isEmpty)
              EmptyState(
                icon: Icons.free_breakfast_outlined,
                title: vm.isToday ? 'Hết lớp rồi' : 'Ngày này không có lớp',
                message: vm.isToday ? 'Không còn buổi nào trong hôm nay.' : null,
              )
            else
              for (final session in list) ...[
                SessionTile(
                  session: session,
                  chip: vm.status.chip(session),
                  onTap: () => showSessionDetail(context, session, user),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  /// Thẻ buổi đang diễn ra. Chữ trên thẻ khác nhau giữa sinh viên và giảng viên.
  Widget _ongoingCard(BuildContext context, HomeViewModel vm, ClassSession session) {
    String button = 'Mở mã QR của lớp';
    String? note = '${vm.status.countText(session)} có mặt';
    if (vm.user.isStudent) {
      final attended = vm.status.isAttended(session);
      button = attended ? 'Đã điểm danh, xem lại' : 'Quét mã của lớp';
      note = attended ? 'Bạn đã có mặt' : null;
    }
    return OngoingCard(
      session: session,
      buttonLabel: button,
      note: note,
      onTap: () => context.go('/qr'),
    );
  }
}

/// Dải chọn ngày: thứ hai đến chủ nhật của tuần này.
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.vm});

  final HomeViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 6,
      children: [
        for (final day in vm.weekDays) Expanded(child: _dayBox(context, day)),
      ],
    );
  }

  /// Một ô ngày. Ngày đang chọn có nền màu nhấn, hôm nay có dấu chấm.
  Widget _dayBox(BuildContext context, DateTime day) {
    final c = context.colors;
    final selected = sameDay(day, vm.selectedDay);
    final isToday = sameDay(day, DateTime.now());
    final textColor = selected ? c.onAccent : c.text;
    return Pressable(
      onTap: () => vm.selectDay(day),
      scale: 0.92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260), // đổi màu từ từ
        height: 64,
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            Text(
              weekdayShort[day.weekday - 1], // T2, T3, ...
              style: AppText.body(12, selected ? c.onAccent.withValues(alpha: 0.75) : c.muted),
            ),
            Text('${day.day}', style: AppText.display(18, textColor)),
            // Dấu chấm của hôm nay; ngày khác thì trong suốt
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? (selected ? c.onAccent : c.accent) : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
