import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

enum ScanPhase { idle, scanning, verifying, success, error }

/// Luồng điểm danh bằng QR thật của sinh viên:
/// - Bật camera quét mã QR qua mobile_scanner (hoặc nhập mã thủ công khi không có camera)
/// - Gửi token lên backend để xác thực chữ ký, thời hạn 60s, trạng thái buổi học,
///   quyền thuộc lớp, thiết bị hợp lệ và chống điểm danh trùng
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    refresh();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  bool _disposed = false;
  String? _lastHandledToken;
  DateTime? _lastHandledAt;

  ScanPhase phase = ScanPhase.idle;
  bool cameraActive = false;
  String? error;
  String? errorCode;
  String? cameraError;
  ClassSession? session;
  AttendanceRecord? result;

  Future<void> refresh() async {
    try {
      final s = await _schedule.ongoing(user, DateTime.now());
      if (_disposed) return;
      session = s;
      notifyListeners();
    } catch (_) {
      // Giữ trạng thái hiện tại nếu chưa lấy được lịch đang diễn ra.
    }
  }

  void startCamera() {
    error = null;
    errorCode = null;
    cameraError = null;
    result = null;
    _lastHandledToken = null;
    cameraActive = true;
    phase = ScanPhase.scanning;
    notifyListeners();
  }

  void stopCamera() {
    cameraActive = false;
    if (phase == ScanPhase.scanning) {
      phase = ScanPhase.idle;
    }
    notifyListeners();
  }

  void setCameraError(String message) {
    cameraError = message;
    cameraActive = false;
    if (phase == ScanPhase.scanning) {
      phase = ScanPhase.idle;
    }
    notifyListeners();
  }

  Future<void> onQrDetected(String rawValue) async {
    final token = rawValue.trim();
    if (token.isEmpty || phase == ScanPhase.verifying) return;

    // Chống gửi lặp cùng một mã QR liên tục trong vòng 2 giây.
    final now = DateTime.now();
    if (_lastHandledToken == token &&
        _lastHandledAt != null &&
        now.difference(_lastHandledAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastHandledToken = token;
    _lastHandledAt = now;

    await submitToken(token);
  }

  Future<void> submitToken(String token) async {
    if (phase == ScanPhase.verifying) return;
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      _fail('INVALID_QR', 'Mã QR không hợp lệ.');
      return;
    }

    error = null;
    errorCode = null;
    cameraActive = false;
    phase = ScanPhase.verifying;
    notifyListeners();

    try {
      final rec = await _attendance.scanQr(student: user, token: trimmed);
      if (_disposed) return;
      result = rec;
      phase = ScanPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      _fail(e.code, _friendlyMessage(e.code, e.message));
    } catch (_) {
      if (_disposed) return;
      _fail('INTERNAL_ERROR', 'Lỗi hệ thống. Vui lòng thử lại.');
    }
  }

  void _fail(String code, String message) {
    errorCode = code;
    error = message;
    phase = ScanPhase.error;
    notifyListeners();
  }

  String _friendlyMessage(String code, String fallback) {
    switch (code) {
      case 'QR_EXPIRED':
        return 'Mã QR đã hết hạn. Vui lòng quét mã mới.';
      case 'INVALID_QR':
        return 'Mã QR không hợp lệ.';
      case 'SESSION_NOT_OPEN':
        return 'Buổi học chưa mở điểm danh.';
      case 'SESSION_CLOSED':
        return 'Buổi điểm danh đã kết thúc.';
      case 'NOT_ENROLLED':
        return 'Sinh viên không thuộc lớp học này.';
      case 'ALREADY_CHECKED_IN':
        return 'Bạn đã điểm danh trong buổi học này rồi.';
      case 'INVALID_DEVICE':
        return fallback.isNotEmpty ? fallback : 'Thiết bị không hợp lệ.';
      case 'NETWORK_ERROR':
        return 'Không thể kết nối server. Vui lòng kiểm tra mạng.';
      case 'INTERNAL_ERROR':
        return 'Lỗi hệ thống. Vui lòng thử lại.';
      default:
        return fallback;
    }
  }

  void reset() {
    phase = ScanPhase.idle;
    cameraActive = false;
    error = null;
    errorCode = null;
    cameraError = null;
    result = null;
    _lastHandledToken = null;
    notifyListeners();
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
