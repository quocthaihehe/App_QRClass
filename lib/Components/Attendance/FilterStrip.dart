import 'package:flutter/material.dart';

import '../../Models/AttendanceModel.dart';
import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

class FilterStrip extends StatelessWidget {
  FilterStrip({super.key, required this.service});

  final AttendeesService service;

  Widget filterItem(AppColors c, String label, AttendanceStatus? status) {
    bool isSelected = service.filter == status;
    int count = service.rows.length;
    if (status != null) count = service.count(status);
    return Container(
      margin: EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: () => service.setFilter(status),
        scale: 0.95,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? c.accent : c.card,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '$label ($count)',
            style: AppText.body(12, isSelected ? c.onAccent : c.text, weight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          filterItem(c, 'Tất cả', null),
          filterItem(c, 'Có mặt', AttendanceStatus.present),
          filterItem(c, 'Trễ', AttendanceStatus.late),
          filterItem(c, 'Có phép', AttendanceStatus.excused),
          filterItem(c, 'Vắng', AttendanceStatus.absent),
        ],
      ),
    );
  }
}
