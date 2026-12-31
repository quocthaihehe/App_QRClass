import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';
import '../Common/Pressable.dart';

class LiveCountCard extends StatelessWidget {
  LiveCountCard({
    super.key,
    required this.attended,
    required this.total,
    required this.onOpenList,
  });

  final int attended;
  final int total;
  final void Function() onOpenList;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đã điểm danh (trực tiếp)', style: AppText.body(13, c.muted)),
                SizedBox(height: 2),
                Text(
                  '$attended/$total',
                  style: AppText.display(26, c.text, weight: FontWeight.w800),
                ),
              ],
            ),
          ),
          Pressable(
            onTap: onOpenList,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(99)),
              child: Text(
                'Bảng trực tiếp',
                style: AppText.body(14, c.accent, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
