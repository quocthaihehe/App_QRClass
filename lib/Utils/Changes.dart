import 'dart:async';

import 'package:flutter/foundation.dart';

class Changes extends ChangeNotifier {
  DateTime _last = DateTime(2000);
  Timer? _timer;

  void ping() {
    _timer?.cancel();
    _timer = null;
    _last = DateTime.now();
    notifyListeners();
  }

  /// Báo nhiều lần liên tục thì gộp lại, tối đa một lần mỗi [gap]
  void pingThrottled(Duration gap) {
    if (_timer != null) return;
    Duration wait = gap - DateTime.now().difference(_last);
    if (wait <= Duration.zero) {
      ping();
    } else {
      _timer = Timer(wait, ping);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
