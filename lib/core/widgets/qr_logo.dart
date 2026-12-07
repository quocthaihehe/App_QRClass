import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Logo: 4 ô vuông, một ô màu nhấn, kèm chữ "qrclass".
class QrLogo extends StatelessWidget {
  const QrLogo({super.key, this.size = 26, this.showWord = true});

  final double size;
  final bool showWord;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cell = size / 2 - 1.5;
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
          const SizedBox(width: 9),
          Text('qrclass', style: AppText.display(19, c.text, spacing: -0.02)),
        ],
      ],
    );
  }
}
