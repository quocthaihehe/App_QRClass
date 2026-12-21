import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../network/network_status.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Dải báo mất mạng, hiện khi Connectivity Plus báo máy không nối WiFi hay 4G.
/// Tự ẩn khi có mạng lại.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final offline = context.select<NetworkStatus, bool>((n) => n.checked && n.isOffline);
    final c = context.colors;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: !offline
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: margin,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: c.danger,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 10),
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
            ),
    );
  }
}
