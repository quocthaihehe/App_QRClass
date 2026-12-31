import 'package:flutter/material.dart';

import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

/// Chọn ngày và giờ bắt đầu dạy bù bằng bảng chọn có sẵn của Flutter
class MakeupTimeFields extends StatelessWidget {
  MakeupTimeFields({
    super.key,
    required this.day,
    required this.time,
    required this.onDay,
    required this.onTime,
  });

  final DateTime? day;
  final TimeOfDay? time;
  final void Function(DateTime day) onDay;
  final void Function(TimeOfDay time) onTime;

  Future<void> dayClick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    DateTime now = DateTime.now();
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: now,
      lastDate: addDays(now, 180),
      helpText: 'Chọn ngày dạy bù',
    );
    if (picked != null) onDay(picked);
  }

  Future<void> timeClick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    TimeOfDay initial = TimeOfDay(hour: 7, minute: 30);
    if (time != null) initial = time!;
    TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Chọn giờ bắt đầu',
    );
    if (picked != null) onTime(picked);
  }

  Widget box(AppColors c, IconData icon, String text, bool isEmpty, void Function() onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(top: 10),
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: [
            Icon(icon, size: 20, color: c.muted),
            SizedBox(width: 10),
            Expanded(child: Text(text, style: AppText.body(15, isEmpty ? c.muted : c.text))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    String dayText = 'Ngày dạy bù';
    if (day != null) dayText = '${weekdayName(day!)}, ${dmy(day!)}';
    String timeText = 'Giờ bắt đầu';
    if (time != null) timeText = '${two(time!.hour)}:${two(time!.minute)}';
    return Column(
      children: [
        box(c, Icons.calendar_today_outlined, dayText, day == null, () => dayClick(context)),
        box(c, Icons.schedule_rounded, timeText, time == null, () => timeClick(context)),
      ],
    );
  }
}
