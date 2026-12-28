import 'dart:async';

import 'package:flutter/foundation.dart';

/// Đồng hồ của app, cập nhật mỗi giây. Dùng để đếm ngược thời gian buổi học.
class Clock {
  Clock() {
    // Cứ 1 giây thì ghi giờ mới vào [now]; widget đang theo dõi sẽ tự vẽ lại
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      now.value = DateTime.now();
    });
  }

  final ValueNotifier<DateTime> now = ValueNotifier(DateTime.now()); // giờ hiện tại
  late final Timer _timer; // bộ hẹn giờ lặp lại

  void dispose() {
    _timer.cancel(); // dừng bộ hẹn giờ
    now.dispose(); // giải phóng bộ nhớ
  }
}
