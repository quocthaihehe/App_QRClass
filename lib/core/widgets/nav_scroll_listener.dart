import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Giữ trạng thái của thanh điều hướng: true là đang hiện, false là đang ẩn.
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
        // Chỉ xét danh sách chính cuộn dọc, bỏ qua danh sách con
        if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
        if (n is ScrollUpdateNotification) {
          final d = n.scrollDelta ?? 0; // vừa cuộn bao nhiêu, dương là cuộn xuống
          if (n.metrics.pixels <= 0) {
            nav.value = true; // đang ở đầu trang
          } else if (d > 4) {
            nav.value = false; // cuộn xuống
          } else if (d < -4) {
            nav.value = true; // cuộn lên
          }
        }
        return false; // false: để các widget khác vẫn nhận được sự kiện cuộn
      },
      // Nội dung ngắn lại, không còn gì để cuộn: hiện lại thanh, nếu không nó sẽ ẩn mãi
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          if (n.depth == 0 && n.metrics.maxScrollExtent <= 0) nav.value = true;
          return false;
        },
        child: child,
      ),
    );
  }
}
