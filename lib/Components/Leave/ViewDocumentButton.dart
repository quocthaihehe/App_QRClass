import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

class ViewDocumentButton extends StatelessWidget {
  ViewDocumentButton({super.key, required this.onTap});

  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(Icons.description_outlined, size: 18, color: c.accent),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Xem và in đơn',
                style: AppText.body(14, c.accent, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
