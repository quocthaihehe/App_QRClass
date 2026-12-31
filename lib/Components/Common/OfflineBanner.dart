import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Utils/Network/NetworkStatus.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class OfflineBanner extends StatelessWidget {
  OfflineBanner({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    bool isOnline = context.watch<NetworkStatus>().isOnline;
    if (isOnline) return SizedBox.shrink();
    AppColors c = context.colors;
    return Padding(
      padding: margin,
      child: Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: c.danger,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mất kết nối mạng. Chưa điểm danh được cho tới khi có mạng lại.',
                  style: AppText.body(13, Colors.white, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
