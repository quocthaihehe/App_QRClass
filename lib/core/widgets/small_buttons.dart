import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../motion/pressable.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'tab_back.dart';

/// Nút tròn chỉ có biểu tượng.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.background,
    this.color,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? background; // bỏ trống thì dùng màu thẻ
  final Color? color; // màu biểu tượng, bỏ trống thì dùng màu chữ

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: background ?? c.card, shape: BoxShape.circle),
        child: Icon(icon, color: color ?? c.text, size: 22),
      ),
    );
  }
}

/// Nút quay lại ở góc trên bên trái. [dark] dùng cho màn hình nền tối.
class BackCircleButton extends StatelessWidget {
  const BackCircleButton({super.key, this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final previousTab = TabBack.of(context); // hàm về thẻ trước, null nếu không có
    return Align(
      alignment: Alignment.centerLeft,
      child: RoundButton(
        icon: Icons.arrow_back_rounded,
        background: dark ? ScanColors.frame : null,
        color: dark ? ScanColors.text : null,
        onTap: () {
          if (context.canPop()) {
            context.pop(); // màn hình phụ: đóng lại
          } else if (previousTab != null) {
            previousTab(); // thẻ chính: về thẻ vừa xem trước đó
          } else {
            context.go('/home'); // không có gì trước đó: về Trang chủ
          }
        },
      ),
    );
  }
}

/// Nút nhỏ dạng viên thuốc, nền nhạt.
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: AppText.body(14, c.accent, weight: FontWeight.w600)),
      ),
    );
  }
}

/// Thanh chọn một trong nhiều mục, ví dụ "Chờ duyệt | Đã xử lý".
class SegmentedBar extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels; // chữ của từng mục
  final int selected; // mục đang chọn, tính từ 0
  final ValueChanged<int> onChanged; // gọi khi chọn mục khác

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(i),
                scale: 0.97,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? c.accent : Colors.transparent, // mục đang chọn có màu
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    labels[i],
                    style: AppText.body(14, i == selected ? c.onAccent : c.muted,
                        weight: FontWeight.w600),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
