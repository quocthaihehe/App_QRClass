import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../data/models/class_session.dart';

/// Thẻ "Đang diễn ra": nền màu nhấn, đếm ngược thời gian còn lại của buổi học.
class OngoingCard extends StatelessWidget {
  const OngoingCard({
    super.key,
    required this.session,
    required this.buttonLabel,
    this.note,
    required this.onTap,
  });

  final ClassSession session;
  final String buttonLabel; // chữ trên nút lớn
  final String? note; // dòng nhỏ ở góc phải
  final VoidCallback onTap; // bấm nút lớn

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clock = context.read<Clock>(); // đồng hồ chạy mỗi giây
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Nhãn "Đang diễn ra" và ghi chú bên phải
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: c.onAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: c.onAccent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Đang diễn ra',
                      style: AppText.body(12, c.onAccent, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  note ?? '',
                  textAlign: TextAlign.right,
                  style: AppText.body(13, c.onAccent.withValues(alpha: 0.75)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Tên môn, phòng và giờ học
          Text(
            session.courseName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.display(21, c.onAccent, spacing: -0.01, height: 1.15),
          ),
          const SizedBox(height: 5),
          Text(
            'Phòng ${session.room} · ${hm(session.start)} - ${hm(session.end)}',
            style: AppText.body(14, c.onAccent.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: 18),
          // Đếm ngược: chỉ phần này vẽ lại mỗi giây
          ValueListenableBuilder<DateTime>(
            valueListenable: clock.now,
            builder: (context, now, _) {
              final remaining = session.remaining(now);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        mmss(remaining),
                        style: AppText.display(60, c.onAccent,
                            weight: FontWeight.w800, spacing: -0.05, height: 1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  CountdownRing(
                    progress: session.progress(now),
                    color: c.onAccent,
                    track: c.onAccent.withValues(alpha: 0.18),
                    size: 64,
                    stroke: 6,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          // Nút lớn: quét mã hoặc mở mã QR
          Pressable(
            onTap: onTap,
            child: Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.ink,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                buttonLabel,
                style: AppText.body(16, AppColors.onInk, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
