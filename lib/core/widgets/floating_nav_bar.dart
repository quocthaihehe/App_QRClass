import 'dart:ui';

import 'package:flutter/material.dart';

import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'nav_icons.dart';

/// Thanh điều hướng nổi: 4 tab không nhãn, nút QR nhô lên ở giữa.
/// Thứ tự: 0 Trang chủ, 1 Lịch, 2 QR, 3 Nghỉ phép, 4 Hồ sơ.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.index,
    required this.onTap,
    required this.initials,
    required this.qrRingColor,
  });

  final int index; // thẻ đang chọn
  final ValueChanged<int> onTap; // gọi khi chạm một thẻ, kèm số thứ tự
  final String initials; // chữ trong ảnh đại diện
  final Color qrRingColor; // viền nút QR, trùng màu nền màn hình

  static const double barHeight = 70; // chiều cao thanh
  static const double buttonSize = 64; // cỡ nút QR
  static const double raise = 24; // nút QR nhô lên bao nhiêu

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(barHeight / 2);

    return SizedBox(
      height: barHeight + raise + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Thanh nền bo tròn, mờ như kính, có bóng đổ
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: barHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.40 : 0.10),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.card.withValues(alpha: dark ? 0.82 : 0.80),
                      borderRadius: radius,
                      border: Border.all(color: c.line),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _tab(c, 0, NavIconKind.home)),
                        Expanded(child: _tab(c, 1, NavIconKind.schedule)),
                        const Expanded(child: SizedBox.shrink()), // chỗ trống cho nút QR
                        Expanded(child: _tab(c, 3, NavIconKind.leave)),
                        Expanded(child: _avatarTab(c)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Nút QR nằm giữa, nhô lên trên thanh
          Positioned(
            left: 0,
            right: 0,
            bottom: (barHeight - buttonSize) / 2 + raise,
            child: Center(child: _QrButton(active: index == 2, ringColor: qrRingColor, onTap: () => onTap(2))),
          ),
        ],
      ),
    );
  }

  /// Một thẻ có biểu tượng. Khi được chọn, biểu tượng tô đặc dần.
  Widget _tab(AppColors c, int i, NavIconKind kind) {
    final selected = index == i;
    return _TabSlot(
      selected: selected,
      onTap: () => onTap(i),
      icon: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: selected ? 1 : 0),
        duration: Motion.color,
        curve: Curves.easeOut,
        builder: (context, v, _) => NavIcon(
          kind: kind,
          color: Color.lerp(c.muted, c.text, v)!,
          cut: c.card,
          fill: v,
        ),
      ),
    );
  }

  /// Thẻ Hồ sơ, hiện ảnh đại diện bằng chữ.
  Widget _avatarTab(AppColors c) {
    final selected = index == 4;
    return _TabSlot(
      selected: selected,
      onTap: () => onTap(4),
      icon: AnimatedContainer(
        duration: Motion.color,
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? c.accent : c.muted.withValues(alpha: 0.22),
        ),
        child: Text(
          initials,
          style: AppText.display(10, selected ? c.onAccent : c.muted, weight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Khung của một thẻ: biểu tượng và dấu chấm nhỏ khi được chọn.
class _TabSlot extends StatelessWidget {
  const _TabSlot({required this.selected, required this.onTap, required this.icon});

  final bool selected;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      scale: 0.88,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(height: 5),
            AnimatedScale(
              scale: selected ? 1 : 0,
              duration: Motion.dotMove,
              curve: Motion.dot,
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút QR ở giữa thanh điều hướng.
class _QrButton extends StatelessWidget {
  const _QrButton({required this.active, required this.ringColor, required this.onTap});

  final bool active;
  final Color ringColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      child: AnimatedScale(
        scale: active ? 1.08 : 1,
        duration: Motion.dotMove,
        curve: Motion.spring,
        child: AnimatedContainer(
          duration: Motion.color,
          width: FloatingNavBar.buttonSize,
          height: FloatingNavBar.buttonSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: ringColor, width: 4),
            boxShadow: [
              BoxShadow(
                color: c.accent.withValues(alpha: 0.38),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: NavIcon(kind: NavIconKind.qr, color: c.onAccent, cut: c.accent, size: 26),
        ),
      ),
    );
  }
}
