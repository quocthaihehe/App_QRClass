import 'dart:async';

import 'package:flutter/foundation.dart';

/// Đồng hồ báo mỗi giây. Chỉ bọc các widget cần đếm ngược bằng ValueListenableBuilder.
class Clock {
  final SecondTicker now = SecondTicker();

  void dispose() => now.dispose();
}

/// Bộ đếm chỉ chạy khi có widget đang nghe, không ai nghe thì tắt hẳn.
class SecondTicker extends ChangeNotifier implements ValueListenable<DateTime> {
  Timer? _timer;

  @override
  DateTime get value => DateTime.now();

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _stop();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
