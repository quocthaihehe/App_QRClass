import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/repositories/repositories.dart';

enum ScanPhase { idle, needFace, verifying, success, error }

/// Luồng điểm danh của sinh viên. Camera chưa bật nên "quét" được mô phỏng:
/// lấy mã QR hợp lệ hiện tại của lớp rồi đi qua đúng các bước kiểm tra như thật.
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required FaceRepository face,
  })  : _schedule = schedule,
        _attendance = attendance,
        _face = face {
    refresh();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final FaceRepository _face;
  bool _disposed = false;

  ScanPhase phase = ScanPhase.idle;
  String? error;
  ClassSession? session;
  AttendanceRecord? result;

  Future<void> refresh() async {
    final s = await _schedule.ongoing(user, DateTime.now());
    if (_disposed) return;
    session = s;
    notifyListeners();
  }

  void _fail(String message) {
    error = message;
    phase = ScanPhase.error;
    notifyListeners();
  }

  Future<void> simulateScan({bool skipFace = false}) async {
    if (phase == ScanPhase.verifying) return;
    error = null;
    final s = await _schedule.ongoing(user, DateTime.now());
    if (_disposed) return;
    session = s;
    if (s == null) {
      _fail('Hiện không có lớp nào đang diễn ra.');
      return;
    }
    if (!await _attendance.isOpen(s.id)) {
      _fail('Giảng viên chưa mở điểm danh cho lớp này.');
      return;
    }
    if (!skipFace && !await _face.isRegistered(user.id)) {
      phase = ScanPhase.needFace;
      notifyListeners();
      return;
    }

    phase = ScanPhase.verifying;
    notifyListeners();
    if (!skipFace) {
      final ok = await _face.verify(user.id);
      if (_disposed) return;
      if (!ok) {
        _fail('Khuôn mặt không khớp, thử lại nhé.');
        return;
      }
    }
    try {
      final token = QrTokenService.issue(s.id, DateTime.now());
      result = await _attendance.checkIn(student: user, session: s, token: token);
      if (_disposed) return;
      phase = ScanPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      _fail(e.message);
    }
  }

  void reset() {
    phase = ScanPhase.idle;
    error = null;
    result = null;
    notifyListeners();
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
