import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../data/models/surprise_check.dart';

/// Lời nhắc xác thực kèm đếm ngược. Rung một lần khi có lượt mới.
class SurpriseBanner extends StatefulWidget {
  const SurpriseBanner({super.key, required this.check, required this.onVerify});

  final SurpriseCheck check;
  final VoidCallback onVerify;

  @override
  State<SurpriseBanner> createState() => _SurpriseBannerState();
}

class _SurpriseBannerState extends State<SurpriseBanner> {
  static String? _announced;

  @override
  void initState() {
    super.initState();
    _announce();
  }

  @override
  void didUpdateWidget(SurpriseBanner old) {
    super.didUpdateWidget(old);
    _announce();
  }

  void _announce() {
    if (_announced == widget.check.id) return;
    _announced = widget.check.id;
    HapticFeedback.vibrate();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clock = context.read<Clock>();
    final check = widget.check;
    return ValueListenableBuilder<DateTime>(
      valueListenable: clock.now,
      builder: (context, now, _) {
        if (!check.isActive(now)) return const SizedBox.shrink();
        final left = check.secondsLeft(now);
        return AppCard(
          padding: const EdgeInsets.all(18),
          radius: 24,
          border: true,
          onTap: widget.onVerify,
          child: Row(
            children: [
              CountdownRing(
                progress: left / check.durationSeconds,
                color: c.warning,
                track: c.line,
                size: 52,
                stroke: 5,
                child: Text(
                  '$left',
                  style: AppText.mono(13, c.text, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Điểm danh bất ngờ · ${check.courseCode}',
                      style: AppText.display(16, c.text, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Chạm để xác thực khuôn mặt trong ${left}s',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Xác thực',
                  style: AppText.body(12, c.onAccent, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
