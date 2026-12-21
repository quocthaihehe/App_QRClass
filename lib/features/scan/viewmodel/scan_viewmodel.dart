import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/network/network_status.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/repositories/repositories.dart';

enum ScanPhase { idle, needFace, verifying, success, error }

/// Luồng điểm danh của sinh viên: camera đọc mã, kiểm tra mạng, xác thực khuôn mặt,
/// gửi lên server. Mọi lỗi được quy về một mã trong bảng mã lỗi để màn kết quả
/// hiện đúng câu báo.
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required FaceRepository face,
    required NetworkStatus network,
  })  : _schedule = schedule,
        _attendance = attendance,
        _face = face,
        _network = network {
    refresh();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final FaceRepository _face;
  final NetworkStatus _network;
  bool _disposed = false;

  ScanPhase phase = ScanPhase.idle;
  String? errorCode;
  String? error;
  ClassSession? session;
  AttendanceRecord? result;

  /// Mã vừa quét, giữ lại khi phải hỏi đăng ký khuôn mặt.
  String? _pendingToken;
  ClassSession? _pendingSession;

  ErrorInfo get errorInfo => describeError(errorCode ?? ErrorCodes.unknown, fallbackMessage: error);

  /// Camera chỉ chạy khi đang chờ quét.
  bool get scanning => phase == ScanPhase.idle;

  Future<void> refresh() async {
    final s = await _schedule.ongoing(user, DateTime.now());
    if (_disposed) return;
    session = s;
    notifyListeners();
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
    final sessionId = QrFormat.sessionIdOf(raw.trim());
    if (sessionId == null) {
      _fail(
        ErrorCodes.qrInvalid,
        QrFormat.pairingCodeOf(raw) != null ? 'Đây là mã ghép màn chiếu, không phải mã điểm danh.' : null,
      );
      return;
    }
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
    final s = await _schedule.byId(sessionId);
    if (_disposed) return;
    if (s == null) {
      _fail(ErrorCodes.sessionNotFound, 'Mã này thuộc một buổi học không có trong lịch của bạn.');
      return;
    }
    session = s;
    if (!await _face.isRegistered(user.id)) {
      _pendingToken = raw.trim();
      _pendingSession = s;
      phase = ScanPhase.needFace;
      notifyListeners();
      return;
    }
    await _verifyAndSubmit(s, raw.trim());
  }

  /// Sau hộp thoại "Chưa đăng ký khuôn mặt", người dùng chọn bỏ qua khi chạy thử.
  Future<void> continueWithoutFace() async {
    final token = _pendingToken;
    final s = _pendingSession;
    _pendingToken = null;
    _pendingSession = null;
    if (token == null || s == null) {
      reset();
      return;
    }
    phase = ScanPhase.verifying;
    notifyListeners();
    await _submit(s, token);
  }

  Future<void> _verifyAndSubmit(ClassSession s, String token) async {
    final ok = await _face.verify(user.id);
    if (_disposed) return;
    if (!ok) {
      _fail(ErrorCodes.unknown, 'Khuôn mặt không khớp, thử lại nhé.');
      return;
    }
    await _submit(s, token);
  }

  Future<void> _submit(ClassSession s, String token) async {
    try {
      result = await _attendance.checkIn(student: user, session: s, token: token);
      if (_disposed) return;
      phase = ScanPhase.success;
      notifyListeners();
    } on AttendanceException catch (e) {
      _fail(e.code, e.message);
    }
  }

  /// Chỉ có ở chế độ Mock: lấy mã đang hiệu lực của lớp để thử toàn bộ luồng
  /// khi không có máy giảng viên chiếu mã.
  Future<void> simulateScan() async {
    if (phase != ScanPhase.idle) return;
    final s = await _schedule.ongoing(user, DateTime.now());
    if (_disposed) return;
    session = s;
    if (s == null) {
      _fail(ErrorCodes.sessionNotFound, 'Hiện không có lớp nào đang diễn ra.');
      return;
    }
    try {
      final ticket = await _attendance.currentQr(s.id);
      await onScanned(ticket.token);
    } on AttendanceException catch (e) {
      _fail(e.code, e.message);
    }
  }

  void reset() {
    phase = ScanPhase.idle;
    errorCode = null;
    error = null;
    result = null;
    _pendingToken = null;
    _pendingSession = null;
    notifyListeners();
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
