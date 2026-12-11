import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

enum SurpriseVerifyPhase { loading, ready, needFace, verifying, success, expired, error }

class SurpriseVerifyViewModel extends ChangeNotifier {
  SurpriseVerifyViewModel({
    required this.checkId,
    required this.user,
    required SurpriseCheckRepository surpriseChecks,
    required FaceRepository face,
  })  : _surpriseChecks = surpriseChecks,
        _face = face {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final String checkId;
  final AppUser user;
  final SurpriseCheckRepository _surpriseChecks;
  final FaceRepository _face;

  Timer? _timer;
  bool _disposed = false;

  SurpriseCheck? check;
  SurpriseVerifyPhase phase = SurpriseVerifyPhase.loading;
  String? error;
  int secondsLeft = 0;
  DateTime? verifiedAt;

  Future<void> load() async {
    final c = await _surpriseChecks.byId(checkId);
    if (_disposed) return;
    check = c;
    if (c == null) {
      error = 'Không tìm thấy lượt điểm danh bất ngờ.';
      phase = SurpriseVerifyPhase.error;
      notifyListeners();
      return;
    }
    final now = DateTime.now();
    secondsLeft = c.secondsLeft(now);
    final resp = c.responseFor(user.id);
    if (resp != null && resp.faceMatched) {
      verifiedAt = resp.verifiedAt;
      phase = SurpriseVerifyPhase.success;
    } else if (!c.isActive(now)) {
      phase = SurpriseVerifyPhase.expired;
    } else {
      phase = SurpriseVerifyPhase.ready;
    }
    notifyListeners();
  }

  void _tick() {
    if (_disposed || check == null) return;
    final now = DateTime.now();
    final left = check!.secondsLeft(now);
    var changed = left != secondsLeft;
    secondsLeft = left;
    if (left == 0 &&
        (phase == SurpriseVerifyPhase.ready ||
            phase == SurpriseVerifyPhase.needFace ||
            phase == SurpriseVerifyPhase.error)) {
      phase = SurpriseVerifyPhase.expired;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> verify({bool skipFace = false}) async {
    if (phase == SurpriseVerifyPhase.verifying || check == null) return;
    error = null;

    final now = DateTime.now();
    if (!check!.isActive(now)) {
      phase = SurpriseVerifyPhase.expired;
      notifyListeners();
      return;
    }

    if (!skipFace && !await _face.isRegistered(user.id)) {
      if (_disposed) return;
      phase = SurpriseVerifyPhase.needFace;
      notifyListeners();
      return;
    }

    phase = SurpriseVerifyPhase.verifying;
    notifyListeners();

    final matched = skipFace ? true : await _face.verify(user.id);
    if (_disposed) return;

    try {
      final updated = await _surpriseChecks.submitVerification(
        checkId: check!.id,
        student: user,
        faceMatched: matched,
      );
      if (_disposed) return;
      check = updated;
      verifiedAt = updated.responseFor(user.id)?.verifiedAt ?? DateTime.now();
      phase = SurpriseVerifyPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
      phase = check!.isActive(DateTime.now())
          ? SurpriseVerifyPhase.error
          : SurpriseVerifyPhase.expired;
      notifyListeners();
    }
  }

  void dismissNeedFace() {
    if (phase == SurpriseVerifyPhase.needFace) {
      phase = check != null && check!.isActive(DateTime.now())
          ? SurpriseVerifyPhase.ready
          : SurpriseVerifyPhase.expired;
      notifyListeners();
    }
  }

  String get countdownText => mmss(Duration(seconds: secondsLeft));

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
