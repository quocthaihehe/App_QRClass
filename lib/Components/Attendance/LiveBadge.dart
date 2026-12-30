import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class LiveBadge extends StatelessWidget {
  LiveBadge({
    super.key,
    required this.isOpen,
    required this.connected,
    required this.lastSyncedAt,
  });

  final bool isOpen;
  final ValueListenable<bool> connected;
  final DateTime? lastSyncedAt;

  Widget badge(AppColors c, bool isConnected) {
    Color dotColor = c.muted;
    String label = 'Trực tiếp';
    if (isOpen) dotColor = c.accent;
    if (lastSyncedAt != null) label = 'Trực tiếp · ${hms(lastSyncedAt!)}';
    if (!isConnected) {
      dotColor = c.danger;
      label = 'Đang nối lại...';
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          SizedBox(width: 7),
          Text(label, style: AppText.mono(11, c.text, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return ValueListenableBuilder<bool>(
      valueListenable: connected,
      builder: (context, isConnected, child) => badge(c, isConnected),
    );
  }
}
