import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/class_session.dart';

/// Một dòng buổi học: giờ, tên môn, phòng và nhãn trạng thái.
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session, required this.chip, this.onTap});

  final ClassSession session;
  final StatusChip chip; // nhãn bên phải
  final VoidCallback? onTap; // mở chi tiết buổi học

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: session.hasEnded(DateTime.now()) ? 0.6 : 1, // buổi đã qua thì mờ đi
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // Giờ bắt đầu và kết thúc
            SizedBox(
              width: 52,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hm(session.start), style: AppText.mono(14, c.text, weight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(hm(session.end), style: AppText.mono(12, c.muted)),
                ],
              ),
            ),
            // Đường kẻ dọc
            Container(width: 1, height: 36, color: c.line),
            const SizedBox(width: 14),
            // Tên môn và phòng
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(16, c.text, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text('Phòng ${session.room}', style: AppText.body(13, c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            chip,
          ],
        ),
      ),
    );
  }
}
