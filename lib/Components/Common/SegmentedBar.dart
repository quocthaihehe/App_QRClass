import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import 'Pressable.dart';

class SegmentedBar extends StatelessWidget {
  SegmentedBar({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.height = 42,
    this.fontSize = 14,
  });

  final List<String> labels;

  final int selected;
  final void Function(int index) onChanged;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Container(
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(i),
                scale: 0.97,
                child: Container(
                  height: height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? c.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    labels[i],
                    style: AppText.body(
                      fontSize,
                      i == selected ? c.onAccent : c.muted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
