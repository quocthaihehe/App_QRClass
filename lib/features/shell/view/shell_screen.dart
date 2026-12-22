import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../../surprise/viewmodel/active_surprise_viewmodel.dart';
import '../../surprise/widgets/surprise_banner.dart';

class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    final nav = context.read<NavVisibility>();
    final c = context.colors;
    final index = navigationShell.currentIndex;
    final onScan = index == 2 && user?.role == UserRole.student;
    final bottom = math.max(24.0, MediaQuery.paddingOf(context).bottom + 8);

    return ChangeNotifierProvider(
      key: ValueKey(user?.id),
      create: (ctx) => ActiveSurpriseViewModel(
        user: user,
        surpriseChecks: ctx.read<SurpriseCheckRepository>(),
        live: ctx.read<AttendanceRepository>().liveConnected,
      ),
      child: Scaffold(
        backgroundColor: onScan ? ScanColors.bg : c.bg,
        body: Stack(
          children: [
            // Tách lớp vẽ: nội dung đổi thì thanh điều hướng không phải vẽ lại, và ngược lại.
            Positioned.fill(child: RepaintBoundary(child: navigationShell)),
            // Banner mất mạng nằm trên mọi tab, dưới thanh trạng thái.
            Positioned(
              left: 16,
              right: 16,
              top: MediaQuery.paddingOf(context).top + 6,
              child: Column(
                children: [
                  const OfflineBanner(),
                  // Trang chủ đã có lời nhắc trong danh sách; thẻ khác thì hiện đè lên trên.
                  if (index != 0) const _SurpriseReminder(),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: bottom,
              child: _SlidingNav(
                child: FloatingNavBar(
                  index: index,
                  initials: user?.initials ?? '',
                  qrRingColor: onScan ? ScanColors.bg : c.bg,
                  onTap: (i) {
                    nav.value = true;
                    navigationShell.goBranch(i, initialLocation: i == index);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurpriseReminder extends StatelessWidget {
  const _SurpriseReminder();

  @override
  Widget build(BuildContext context) {
    final check = context.watch<ActiveSurpriseViewModel>().check;
    if (check == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SurpriseBanner(
        check: check,
        onVerify: () => context.push('/surprise/${check.id}'),
      ),
    );
  }
}

/// Trượt thanh điều hướng xuống khi cuộn. Tách riêng để lúc ẩn/hiện chỉ dựng lại phần này.
class _SlidingNav extends StatelessWidget {
  const _SlidingNav({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visible = context.select<NavVisibility, bool>((n) => n.value);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1.8),
        duration: Motion.navSlide,
        curve: Motion.standard,
        child: RepaintBoundary(child: child),
      ),
    );
  }
}
