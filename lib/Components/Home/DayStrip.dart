import 'package:flutter/material.dart';

import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

class DayStrip extends StatelessWidget {
  DayStrip({
    super.key,
    required this.days,
    required this.selectedDay,
    required this.onSelect,
  });

  final List<DateTime> days;
  final DateTime selectedDay;
  final void Function(DateTime day) onSelect;

  Widget dayBox(AppColors c, int index) {
    DateTime day = days[index];
    Color background = c.card;
    Color labelColor = c.muted;
    Color numberColor = c.text;
    Color dotColor = c.accent;
    if (sameDay(day, selectedDay)) {
      background = c.accent;
      labelColor = c.onAccent.withValues(alpha: 0.75);
      numberColor = c.onAccent;
      dotColor = c.onAccent;
    }
    // Chỉ hôm nay mới có chấm
    if (!sameDay(day, DateTime.now())) {
      dotColor = Colors.transparent;
    }
    return Container(
      height: 64,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(22)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(weekdayShort[index], style: AppText.body(12, labelColor)),
          SizedBox(height: 3),
          Text('${day.day}', style: AppText.display(18, numberColor)),
          SizedBox(height: 3),
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Row(
      children: [
        for (int i = 0; i < days.length; i++)
          Expanded(
            child: Container(
              margin: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: Pressable(
                onTap: () => onSelect(days[i]),
                scale: 0.92,
                child: dayBox(c, i),
              ),
            ),
          ),
      ],
    );
  }
}
