import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/AppCard.dart';

class ClosedCard extends StatelessWidget {
  ClosedCard({super.key, required this.ended, required this.busy, required this.onOpen});

  final bool ended;
  final bool busy;
  final void Function() onOpen;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    String title = 'Chưa mở điểm danh';
    String message = 'Mở điểm danh để sinh mã QR. Sinh viên chỉ quét được khi mã còn hiệu lực.';
    if (ended) {
      title = 'Buổi học đã kết thúc';
      message = 'Không mở lại được nữa. Vào Bảng trực tiếp nếu cần sửa tay cho sinh viên.';
    }
    return AppCard(
      radius: 36,
      padding: EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(22)),
            child: Icon(Icons.qr_code_2_rounded, color: c.accent, size: 34),
          ),
          SizedBox(height: 16),
          Text(title, style: AppText.display(20, c.text)),
          SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body(14, c.muted, height: 1.4),
          ),
          if (!ended)
            Container(
              margin: EdgeInsets.only(top: 20),
              child: AppButton(label: 'Mở điểm danh', loading: busy, onTap: onOpen),
            ),
        ],
      ),
    );
  }
}
