import 'package:flutter/material.dart';

import '../../data/models/attendance_record.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum ChipTone { success, warning, danger, neutral, accent }

extension AttendanceStatusTone on AttendanceStatus {
  ChipTone get tone => switch (this) {
        AttendanceStatus.present => ChipTone.success,
        AttendanceStatus.late => ChipTone.warning,
        AttendanceStatus.excused => ChipTone.accent,
        AttendanceStatus.absent => ChipTone.danger,
      };
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, this.tone = ChipTone.neutral});

  final String label;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Color fg = switch (tone) {
      ChipTone.success => c.success,
      ChipTone.warning => c.warning,
      ChipTone.danger => c.danger,
      ChipTone.neutral => c.muted,
      ChipTone.accent => c.accent,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: AppText.body(12, fg, weight: FontWeight.w600)),
    );
  }
}
