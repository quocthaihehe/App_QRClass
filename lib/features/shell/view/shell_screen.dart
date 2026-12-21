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
import '../../auth/viewmodel/auth_viewmodel.dart';

class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    final visible = context.select<NavVisibility, bool>((n) => n.value);
    final nav = context.read<NavVisibility>();
    final c = context.colors;
    final index = navigationShell.currentIndex;
    final onScan = index == 2 && user?.role == UserRole.student;
    final bottom = math.max(24.0, MediaQuery.paddingOf(context).bottom + 8);

    return Scaffold(
      backgroundColor: onScan ? ScanColors.bg : c.bg,
      body: Stack(
        children: [
          Positioned.fill(child: navigationShell),
          // Banner mất mạng nằm trên mọi tab, dưới thanh trạng thái.
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.paddingOf(context).top + 6,
            child: const OfflineBanner(),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: bottom,
            child: IgnorePointer(
              ignoring: !visible,
              child: AnimatedSlide(
                offset: visible ? Offset.zero : const Offset(0, 1.8),
                duration: Motion.navSlide,
                curve: Motion.standard,
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: Motion.navSlide,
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
            ),
          ),
        ],
      ),
    );
  }
}
