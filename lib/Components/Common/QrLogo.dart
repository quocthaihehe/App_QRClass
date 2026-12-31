import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class QrLogo extends StatelessWidget {
  QrLogo({super.key, this.size = 26, this.showWord = true});

  final double size;
  final bool showWord;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    double cell = size / 2 - 1.5;
    Widget sq(Color color) => Container(
          width: cell,
          height: cell,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(cell * 0.3),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [sq(c.text), sq(c.accent)],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [sq(c.text), sq(c.text)],
              ),
            ],
          ),
        ),
        if (showWord) ...[
          SizedBox(width: 9),
          Text('qrclass', style: AppText.display(19, c.text, spacing: -0.02)),
        ],
      ],
    );
  }
}
