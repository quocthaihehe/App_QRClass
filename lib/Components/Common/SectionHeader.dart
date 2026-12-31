import 'package:flutter/material.dart';

import 'Pressable.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class SectionHeader extends StatelessWidget {
  SectionHeader({super.key, required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Row(
      children: [
        Expanded(child: Text(title, style: AppText.display(18, c.text))),
        if (action != null)
          Pressable(
            onTap: onAction,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Text(action!, style: AppText.body(14, c.accent, weight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }
}
