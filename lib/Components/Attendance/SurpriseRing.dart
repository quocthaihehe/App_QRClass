import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/CountdownRing.dart';

class SurpriseRing extends StatelessWidget {
  SurpriseRing({super.key, required this.secondsLeft, required this.durationSeconds});

  final ValueListenable<int> secondsLeft;
  final int durationSeconds;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return ValueListenableBuilder<int>(
      valueListenable: secondsLeft,
      builder: (context, left, child) => CountdownRing(
        progress: left / durationSeconds,
        color: c.accent,
        track: c.line,
        size: 46,
        stroke: 5,
        child: Text('$left', style: AppText.mono(12, c.text, weight: FontWeight.w700)),
      ),
    );
  }
}
