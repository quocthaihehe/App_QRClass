import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// true = thanh điều hướng đang hiện.
class NavVisibility extends ValueNotifier<bool> {
  NavVisibility() : super(true);
}

/// Cuộn xuống thì ẩn thanh điều hướng, cuộn lên thì hiện lại.
class NavScrollListener extends StatelessWidget {
  const NavScrollListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final nav = context.read<NavVisibility>();
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
        if (n is ScrollUpdateNotification) {
          final d = n.scrollDelta ?? 0;
          if (n.metrics.pixels <= 0) {
            nav.value = true;
          } else if (d > 4) {
            nav.value = false;
          } else if (d < -4) {
            nav.value = true;
          }
        }
        return false;
      },
      child: child,
    );
  }
}
