import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/SurpriseBanner.dart';
import '../../Components/Common/FloatingNavBar.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/OfflineBanner.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Models/UserModel.dart';
import '../../Services/Attendance/ActiveSurpriseService.dart';
import '../../Utils/Motion.dart';
import '../../Utils/Theme/AppColors.dart';

class ShellView extends StatelessWidget {
  ShellView({super.key, required this.user, required this.navigationShell});

  final UserModel user;
  final StatefulNavigationShell navigationShell;

  void tabClick(BuildContext context, int index) {
    context.read<NavVisibility>().value = true;
    navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex);
  }

  Widget surpriseReminder(BuildContext context) {
    SurpriseCheckModel? check = context.watch<ActiveSurpriseService>().check;
    if (check == null || navigationShell.currentIndex == 0) return SizedBox.shrink();
    return Container(
      margin: EdgeInsets.only(top: 6),
      child: SurpriseBanner(
        check: check,
        onVerify: () => context.push('/surprise/${check.id}'),
      ),
    );
  }

  Widget navBar(BuildContext context, Color background) {
    bool visible = context.watch<NavVisibility>().value;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : Offset(0, 1.8),
        duration: Motion.navSlide,
        curve: Motion.standard,
        child: RepaintBoundary(
          child: FloatingNavBar(
            index: navigationShell.currentIndex,
            initials: user.initials,
            qrRingColor: background,
            onTap: (index) => tabClick(context, index),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Color background = context.colors.bg;
    if (user.isStudent && navigationShell.currentIndex == 2) {
      background = ScanColors.bg;
    }
    EdgeInsets padding = MediaQuery.paddingOf(context);

    return ChangeNotifierProvider(
      create: (context) => ActiveSurpriseService(
        isStudent: user.isStudent,
        surpriseRepository: context.read(),
        attendanceRepository: context.read(),
      ),
      child: Scaffold(
        backgroundColor: background,
        body: Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(child: navigationShell)),
            Positioned(
              left: 16,
              right: 16,
              top: padding.top + 6,
              child: Column(
                children: [
                  OfflineBanner(),
                  Builder(builder: surpriseReminder),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: math.max(24, padding.bottom + 8),
              child: Builder(builder: (context) => navBar(context, background)),
            ),
          ],
        ),
      ),
    );
  }
}
