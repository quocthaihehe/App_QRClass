import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

typedef ChipInfo = ({String label, ChipTone tone});

/// Buổi đã qua mà không có trạng thái nghĩa là giảng viên không mở điểm danh, không phải vắng.
ChipInfo studentChip(ClassSession s, AttendanceStatus? status, DateTime now) {
  if (status != null) return (label: status.label, tone: status.tone);
  if (s.isOngoing(now)) return (label: 'Chưa điểm danh', tone: ChipTone.warning);
  if (s.hasEnded(now)) return (label: 'Không điểm danh', tone: ChipTone.neutral);
  return (label: 'Sắp tới', tone: ChipTone.neutral);
}

ChipInfo lecturerChip(ClassSession s, SessionCount? count, DateTime now) {
  if (s.isUpcoming(now) || count == null) return (label: 'Sắp tới', tone: ChipTone.neutral);
  return (
    label: '${count.attended}/${count.roster}',
    tone: s.isOngoing(now) ? ChipTone.accent : ChipTone.neutral,
  );
}

class SessionTile extends StatelessWidget {
  const SessionTile({
    super.key,
    required this.session,
    required this.chip,
    this.dim = false,
    this.onTap,
  });

  final ClassSession session;
  final ChipInfo chip;
  final bool dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Buổi đã qua dùng màu chữ nhạt, không dùng Opacity (phải vẽ qua lớp đệm riêng).
    final strong = dim ? c.muted : c.text;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hm(session.start), style: AppText.mono(14, strong, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(hm(session.end), style: AppText.mono(12, c.muted)),
              ],
            ),
          ),
          Container(width: 1, height: 36, color: c.line),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.courseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(16, strong, weight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  'Phòng ${session.room}',
                  style: AppText.body(13, c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(label: chip.label, tone: chip.tone),
        ],
        ),
    );
  }
}
