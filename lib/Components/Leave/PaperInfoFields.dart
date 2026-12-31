import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

/// Các ô tự điền để in trên đơn. Bỏ trống thì đơn chừa dòng chấm để viết tay
class PaperInfoFields extends StatelessWidget {
  PaperInfoFields({
    super.key,
    this.classController,
    required this.phoneController,
    required this.placeController,
  });

  /// Đơn của giảng viên không có ô lớp
  final TextEditingController? classController;
  final TextEditingController phoneController;
  final TextEditingController placeController;

  Widget field(
    AppColors c,
    TextEditingController controller,
    String hint,
    int maxLength, {
    TextInputType? keyboard,
  }) {
    return Container(
      margin: EdgeInsets.only(top: 10),
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        keyboardType: keyboard,
        style: AppText.body(15, c.text),
        decoration: InputDecoration(hintText: hint, fillColor: c.bg, counterText: ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Thông tin in trên đơn', style: AppText.body(14, c.text, weight: FontWeight.w600)),
        SizedBox(height: 2),
        Text('Bỏ trống thì đơn chừa chỗ để viết tay.', style: AppText.body(13, c.muted)),
        if (classController != null) field(c, classController!, 'Lớp', 30),
        field(c, phoneController, 'Số điện thoại', 20, keyboard: TextInputType.phone),
        field(c, placeController, 'Nơi làm đơn, ví dụ: Hà Nội', 60),
      ],
    );
  }
}
