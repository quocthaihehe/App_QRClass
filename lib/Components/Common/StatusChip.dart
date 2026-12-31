import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

enum ChipTone { success, warning, danger, neutral, accent }

ChipTone statusTone(AttendanceStatus status) {
  if (status == AttendanceStatus.present) return ChipTone.success;
  if (status == AttendanceStatus.late) return ChipTone.warning;
  if (status == AttendanceStatus.excused) return ChipTone.accent;
  return ChipTone.danger;
}

class StatusChip extends StatelessWidget {
  StatusChip({super.key, required this.label, this.tone = ChipTone.neutral});

  final String label;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    Color color = c.muted;
    if (tone == ChipTone.success) color = c.success;
    if (tone == ChipTone.warning) color = c.warning;
    if (tone == ChipTone.danger) color = c.danger;
    if (tone == ChipTone.accent) color = c.accent;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: AppText.body(12, color, weight: FontWeight.w600)),
    );
  }
}
