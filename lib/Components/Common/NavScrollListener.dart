import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class NavVisibility extends ValueNotifier<bool> {
  NavVisibility() : super(true);
}

class NavScrollListener extends StatelessWidget {
  NavScrollListener({super.key, required this.child});

  final Widget child;

  bool _onScroll(BuildContext context, ScrollUpdateNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) return false;
    if (notification.scrollDelta == null) return false;

    NavVisibility nav = context.read<NavVisibility>();
    double delta = notification.scrollDelta!;
    if (notification.metrics.pixels <= 0 || delta < -4) {
      nav.value = true;
    } else if (delta > 4) {
      nav.value = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (notification) => _onScroll(context, notification),
      child: child,
    );
  }
}
