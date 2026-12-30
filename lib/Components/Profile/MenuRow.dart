import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

class MenuRow extends StatelessWidget {
  MenuRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final void Function() onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Column(
      children: [
        Pressable(
          onTap: onTap,
          scale: 0.99,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(icon, size: 22, color: danger ? c.danger : c.muted),
                SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: AppText.body(15, danger ? c.danger : c.text, weight: FontWeight.w600),
                  ),
                ),
                if (trailing != null)
                  Container(margin: EdgeInsets.only(right: 6), child: trailing),
                if (!danger) Icon(Icons.chevron_right_rounded, color: c.muted, size: 22),
              ],
            ),
          ),
        ),
        if (!danger) Divider(height: 1, thickness: 1, indent: 56, color: c.line),
      ],
    );
  }
}
