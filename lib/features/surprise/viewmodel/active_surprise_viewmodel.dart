import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/app_activity.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

/// Lượt điểm danh bất ngờ đang chờ sinh viên này xác thực, dùng chung cho mọi thẻ.
class ActiveSurpriseViewModel extends LoadViewModel {
  ActiveSurpriseViewModel({
    required this.user,
    required SurpriseCheckRepository surpriseChecks,
    required ValueListenable<bool> live,
  })  : _surpriseChecks = surpriseChecks,
        _live = live {
    if (user?.role != UserRole.student) return;
    _surpriseChecks.changes.addListener(load);
    AppActivity.foreground.addListener(_refresh);
    // Bình thường server báo ngay. Chưa nối được đường báo trực tiếp thì tự hỏi 10 giây một lần.
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_live.value) _refresh();
    });
    load();
  }

  final AppUser? user;
  final SurpriseCheckRepository _surpriseChecks;
  final ValueListenable<bool> _live;
  Timer? _timer;

  SurpriseCheck? check;

  void _refresh() {
    if (AppActivity.foreground.value) load();
  }

  @override
  Future<bool> fetch() async {
    check = await _surpriseChecks.activeForStudent(user!, DateTime.now());
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _surpriseChecks.changes.removeListener(load);
    AppActivity.foreground.removeListener(_refresh);
    super.dispose();
  }
}
