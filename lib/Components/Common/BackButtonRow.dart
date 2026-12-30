import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'RoundIconButton.dart';

class BackButtonRow extends StatelessWidget {
  BackButtonRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundIconButton(
          icon: Icons.arrow_back_rounded,
          label: 'Quay lại',
          onTap: () => context.pop(),
        ),
      ],
    );
  }
}
