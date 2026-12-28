import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';

/// Khung chung của 5 màn hình chính: nội dung ở dưới, thanh điều hướng nổi ở trên.
class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell; // màn hình của thẻ đang chọn

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    final nav = context.watch<NavVisibility>();
    final visible = nav.value; // thanh điều hướng đang hiện hay ẩn
    final index = navigationShell.currentIndex; // thẻ đang chọn
    // Màn quét mã của sinh viên luôn có nền tối
    final onScan = index == 2 && user != null && user.isStudent;
    final background = onScan ? ScanColors.bg : context.colors.bg;
    // Cách mép dưới ít nhất 24, nhiều hơn nếu máy có thanh cử chỉ
    final bottom = math.max(24.0, MediaQuery.paddingOf(context).bottom + 8);

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          // Nội dung màn hình
          Positioned.fill(child: navigationShell),
          // Thanh điều hướng: trượt xuống và mờ dần khi ẩn
          Positioned(
            left: 18,
            right: 18,
            bottom: bottom,
            child: IgnorePointer(
              ignoring: !visible, // đang ẩn thì không nhận chạm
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
                    qrRingColor: background,
                    onTap: (i) {
                      nav.value = true; // chuyển thẻ thì hiện lại thanh
                      // Chạm lại thẻ đang mở thì quay về đầu thẻ đó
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
