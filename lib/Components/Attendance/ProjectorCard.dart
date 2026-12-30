import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppCard.dart';

class ProjectorCard extends StatelessWidget {
  ProjectorCard({super.key, required this.onTap});

  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.cast_rounded, color: c.accent, size: 22),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ghép màn chiếu', style: AppText.display(16, c.text, weight: FontWeight.w700)),
                SizedBox(height: 2),
                Text(
                  'Chiếu mã qua laptop và máy chiếu cho cả lớp quét',
                  style: AppText.body(13, c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}
