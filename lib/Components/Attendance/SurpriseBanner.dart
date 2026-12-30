import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../../Utils/Clock.dart';
import '../Common/AppCard.dart';
import '../Common/CountdownRing.dart';
import '../../Models/SurpriseCheckModel.dart';

class SurpriseBanner extends StatefulWidget {
  SurpriseBanner({super.key, required this.check, required this.onVerify});

  final SurpriseCheckModel check;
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
    AppColors c = context.colors;
    Clock clock = context.read<Clock>();
    SurpriseCheckModel check = widget.check;
    return ValueListenableBuilder<DateTime>(
      valueListenable: clock.now,
      builder: (context, now, _) {
        if (!check.isActive(now)) return SizedBox.shrink();
        int left = check.secondsLeft(now);
        return AppCard(
          padding: EdgeInsets.all(18),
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
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Điểm danh bất ngờ · ${check.courseCode}',
                      style: AppText.display(16, c.text, weight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Chạm để xác thực khuôn mặt trong ${left}s',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
