import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../Common/Pressable.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../../Utils/Clock.dart';
import '../../Utils/Format.dart';
import '../Common/CountdownRing.dart';
import '../../Models/SessionModel.dart';

class OngoingCard extends StatelessWidget {
  OngoingCard({
    super.key,
    required this.session,
    required this.buttonLabel,
    required this.subLabel,
    required this.onTap,
  });

  final SessionModel session;
  final String buttonLabel;
  
  final String subLabel;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    Clock clock = context.read<Clock>();
    return Container(
      padding: EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: c.onAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: c.onAccent, shape: BoxShape.circle),
                    ),
                    SizedBox(width: 7),
                    Text(
                      'Đang diễn ra',
                      style: AppText.body(12, c.onAccent, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Spacer(),
              if (subLabel != '')
                Text(subLabel, style: AppText.body(13, c.onAccent.withValues(alpha: 0.75))),
            ],
          ),
          SizedBox(height: 16),
          Text(
            session.courseName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.display(21, c.onAccent, spacing: -0.01, height: 1.15),
          ),
          SizedBox(height: 5),
          Text(
            'Phòng ${session.room} · ${hm(session.start)} - ${hm(session.end)}',
            style: AppText.body(14, c.onAccent.withValues(alpha: 0.75)),
          ),
          SizedBox(height: 18),
          ValueListenableBuilder<DateTime>(
            valueListenable: clock.now,
            builder: (context, now, child) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        mmss(session.remaining(now)),
                        style: AppText.display(60, c.onAccent,
                            weight: FontWeight.w800, spacing: -0.05, height: 1),
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                  CountdownRing(
                    progress: session.progress(now),
                    color: c.onAccent,
                    track: c.onAccent.withValues(alpha: 0.18),
                    size: 64,
                    stroke: 6,
                  ),
                ],
              );
            },
          ),
          SizedBox(height: 18),
          Pressable(
            onTap: onTap,
            child: Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.ink,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                buttonLabel,
                style: AppText.body(16, AppColors.onInk, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
