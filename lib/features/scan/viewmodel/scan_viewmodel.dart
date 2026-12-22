import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/network/network_status.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/repositories/repositories.dart';

enum ScanPhase { idle, needFace, verifying, success, error }

/// Luồng điểm danh của sinh viên: camera đọc mã, gửi mã lên server ngay khi còn hạn,
/// xác thực khuôn mặt, server ghi nhận. Mọi lỗi được quy về một mã trong bảng mã lỗi để màn kết quả
/// hiện đúng câu báo.
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required NetworkStatus network,
    required this.captureFace,
  })  : _schedule = schedule,
        _attendance = attendance,
        _network = network {
    refresh();
  }

  final AppUser user;

  /// Mở màn chụp khuôn mặt, trả null nếu người dùng đóng hoặc hết giờ.
  final Future<List<double>?> Function(Duration limit) captureFace;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final NetworkStatus _network;
  bool _disposed = false;

  ScanPhase phase = ScanPhase.idle;
  String? errorCode;
  String? error;
  ClassSession? session;
  AttendanceRecord? result;

  /// Lượt quét đã được server chấp nhận, còn hạn thì chụp lại khuôn mặt được mà không phải quét lại mã.
  CheckInPass? _pass;

  ErrorInfo get errorInfo => describeError(errorCode ?? ErrorCodes.unknown, fallbackMessage: error);

  /// Còn đủ thời gian để chụp lại khuôn mặt.
  bool get canRetryFace =>
      phase == ScanPhase.error &&
      (errorCode == ErrorCodes.faceMismatch || errorCode == ErrorCodes.faceCancelled) &&
      (_pass?.timeLeft(DateTime.now()).inSeconds ?? 0) >= 10;

  /// Camera chỉ chạy khi đang chờ quét.
  bool get scanning => phase == ScanPhase.idle;

  Future<void> refresh() async {
    try {
      final s = await _schedule.ongoing(user, DateTime.now());
      if (_disposed) return;
      session = s;
      notifyListeners();
    } on RepositoryException {
      // Tên lớp chỉ để tham khảo, không có vẫn quét được.
    }
  }

  void _fail(String code, [String? message]) {
    if (_disposed) return;
    errorCode = code;
    error = message;
    phase = ScanPhase.error;
    notifyListeners();
  }

  /// Camera đọc được một mã.
  Future<void> onScanned(String raw) async {
    if (phase != ScanPhase.idle) return;
    final token = raw.trim();
    if (QrFormat.sessionIdOf(token) == null) {
      _fail(
        ErrorCodes.qrInvalid,
        QrFormat.pairingCodeOf(raw) != null ? 'Đây là mã ghép màn chiếu, không phải mã điểm danh.' : null,
      );
      return;
    }
    _pass = null;
    phase = ScanPhase.verifying;
    errorCode = null;
    error = null;
    notifyListeners();

    // Connectivity Plus: không có mạng thì dừng ngay. Mã đổi theo thời gian nên
    // không thể lưu lại để gửi sau.
    if (!await _network.refresh()) {
      _fail(ErrorCodes.networkOffline);
      return;
    }
    try {
      final pass = await _attendance.scan(student: user, token: token);
      if (_disposed) return;
      _pass = pass;
      session = pass.session;
    } on AttendanceException catch (e) {
      if (e.code == ErrorCodes.faceNotRegistered && !_disposed) {
        phase = ScanPhase.needFace;
        notifyListeners();
      } else {
        _fail(e.code, e.message);
      }
      return;
    }
    await _verifyFace();
  }

  /// Khuôn mặt chưa khớp hoặc lỡ đóng màn chụp: chụp lại với lượt quét cũ.
  Future<void> retryFace() async {
    if (!canRetryFace) return;
    phase = ScanPhase.verifying;
    notifyListeners();
    await _verifyFace();
  }

  Future<void> _verifyFace() async {
    final pass = _pass!;
    final face = await captureFace(pass.timeLeft(DateTime.now()));
    if (_disposed) return;
    if (face == null) {
      final expired = pass.timeLeft(DateTime.now()) <= Duration.zero;
      _fail(expired ? ErrorCodes.checkinExpired : ErrorCodes.faceCancelled);
      return;
    }
    try {
      result = await _attendance.checkIn(student: user, pass: pass, face: face);
      if (_disposed) return;
      phase = ScanPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      _fail(e.code, e.message);
    }
  }

  void reset() {
    phase = ScanPhase.idle;
    errorCode = null;
    error = null;
    result = null;
    _pass = null;
    notifyListeners();
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
