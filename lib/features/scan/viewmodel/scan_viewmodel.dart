import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

enum ScanPhase { idle, needFace, verifying, success, error }

/// Luồng quét QR và xác minh khuôn mặt trước khi gửi điểm danh lên backend.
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
  String? _pendingToken;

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

  Future<void> scanToken(
    String token, {
    bool skipFace = false,
    Future<bool> Function()? captureFace,
  }) async {
    if (phase == ScanPhase.verifying) return;
    _pendingToken = token;
    error = null;
    try {
      final s = await _schedule.ongoing(user, DateTime.now());
      if (_disposed) return;
      session = s;
      if (s == null) {
        _fail('Hiện không có lớp nào đang diễn ra.');
        return;
      }
      if (!token.startsWith('QRC2|${s.id}|')) {
        _fail('Mã QR không thuộc buổi học hiện tại.');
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
        final captured = await captureFace?.call() ?? false;
        if (!captured) {
          _fail('Chưa chụp được khuôn mặt, hãy thử lại.');
          return;
        }
      }
      result = await _attendance.checkIn(student: user, session: s, token: token);
      if (_disposed) return;
      phase = ScanPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      if (!_disposed) _fail(e.message);
    } catch (e) {
      if (!_disposed) _fail(e.toString());
    }
  }

  Future<void> continueWithQr() async {
    final token = _pendingToken;
    if (token != null) await scanToken(token, skipFace: true);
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
