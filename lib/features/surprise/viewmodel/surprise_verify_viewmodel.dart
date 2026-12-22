import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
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
    required this.captureFace,
  })  : _surpriseChecks = surpriseChecks,
        _face = face {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final String checkId;
  final AppUser user;

  /// Mở màn chụp khuôn mặt, trả null nếu người dùng đóng hoặc hết giờ.
  final Future<List<double>?> Function(Duration limit) captureFace;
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
    final SurpriseCheck? c;
    try {
      c = await _surpriseChecks.byId(checkId);
    } on RepositoryException catch (e) {
      if (_disposed) return;
      error = describeLoadError(e);
      phase = SurpriseVerifyPhase.error;
      notifyListeners();
      return;
    }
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

  Future<void> verify() async {
    if (phase == SurpriseVerifyPhase.verifying) return;
    error = null;
    if (check == null) {
      // Lần tải trước bị lỗi: nút này là "Thử lại".
      phase = SurpriseVerifyPhase.loading;
      notifyListeners();
      return load();
    }

    final now = DateTime.now();
    if (!check!.isActive(now)) {
      phase = SurpriseVerifyPhase.expired;
      notifyListeners();
      return;
    }

    phase = SurpriseVerifyPhase.verifying;
    notifyListeners();
    try {
      // Hỏi trước khi chụp, để không bắt sinh viên chụp rồi mới báo là chưa đăng ký.
      final status = await _face.status(user.id);
      if (_disposed) return;
      if (!status.registered) {
        phase = SurpriseVerifyPhase.needFace;
        notifyListeners();
        return;
      }
      final face = await captureFace(check!.remaining(DateTime.now()));
      if (_disposed) return;
      if (face == null) {
        phase = check!.isActive(DateTime.now()) ? SurpriseVerifyPhase.ready : SurpriseVerifyPhase.expired;
        notifyListeners();
        return;
      }
      final updated = await _surpriseChecks.submitVerification(
        checkId: check!.id,
        student: user,
        face: face,
      );
      if (_disposed) return;
      check = updated;
      verifiedAt = updated.responseFor(user.id)?.verifiedAt ?? DateTime.now();
      phase = SurpriseVerifyPhase.success;
    } on RepositoryException catch (e) {
      if (_disposed) return;
      error = switch (e.code) {
        ErrorCodes.faceMismatch => describeError(e.code).message,
        _ => describeLoadError(e),
      };
      phase = check!.isActive(DateTime.now())
          ? SurpriseVerifyPhase.error
          : SurpriseVerifyPhase.expired;
    }
    notifyListeners();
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
