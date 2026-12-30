import 'package:flutter/material.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class EmptyState extends StatelessWidget {
  EmptyState({super.key, required this.icon, required this.title, this.message});

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.soft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: c.accent, size: 26),
          ),
          SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: AppText.display(17, c.text)),
          if (message != null) ...[
            SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppText.body(14, c.muted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.all(40),
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 3, color: c.accent),
        ),
      ),
    );
  }
}
