import 'dart:async';

import 'package:flutter/foundation.dart';

/// Đồng hồ chạy mỗi giây. Chỉ bọc các widget cần đếm ngược bằng ValueListenableBuilder.
class Clock {
  Clock() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      now.value = DateTime.now();
    });
  }

  final ValueNotifier<DateTime> now = ValueNotifier<DateTime>(DateTime.now());
  Timer? _timer;

  void dispose() {
    _timer?.cancel();
    now.dispose();
  }
}
