import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/CheckInPassModel.dart';
import '../../Models/SessionModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/ScheduleRepository.dart';
import '../../Utils/ErrorCodes.dart';
import '../../Utils/ErrorInfo.dart';
import '../../Utils/Network/NetworkStatus.dart';
import '../../Utils/QrFormat.dart';

enum ScanPhase { idle, needFace, verifying, success, error }

class ScanService extends ChangeNotifier {
  ScheduleRepository _scheduleRepository;
  AttendanceRepository _attendanceRepository;
  NetworkStatus _network;

  /// Mở màn chụp khuôn mặt, trả null nếu chưa chụp được
  Future<List<double>?> Function(Duration limit) captureFace;

  ScanPhase phase = ScanPhase.idle;
  String errorCode = '';
  String error = '';
  SessionModel? session;
  AttendanceModel? result;
  CheckInPassModel? _pass;
  bool _disposed = false;

  ScanService({
    required ScheduleRepository scheduleRepository,
    required AttendanceRepository attendanceRepository,
    required NetworkStatus network,
    required this.captureFace,
  })  : _scheduleRepository = scheduleRepository,
        _attendanceRepository = attendanceRepository,
        _network = network {
    refresh();
  }

  ErrorInfo get errorInfo {
    return describeError(errorCode, message: error);
  }

  /// Lượt quét còn từ 10 giây trở lên thì cho chụp lại, không phải quét lại mã
  bool get canRetryFace {
    if (phase != ScanPhase.error || _pass == null) return false;
    if (errorCode != ErrorCodes.faceMismatch && errorCode != ErrorCodes.faceCancelled) return false;
    return _pass!.timeLeft(DateTime.now()).inSeconds >= 10;
  }

  /// Lấy tên lớp đang học để hiện trên màn. Lỗi thì bỏ qua vì vẫn quét được
  Future<void> refresh() async {
    ApiResponse<SessionModel> response = await _scheduleRepository.getOngoing(DateTime.now());
    if (_disposed || !response.status) return;
    session = response.data;
    notifyListeners();
  }

  Future<void> onScanned(String raw) async {
    if (phase != ScanPhase.idle) return;

    // Bước 1: mã có đúng dạng không
    String token = raw.trim();
    if (QrFormat.sessionIdOf(token) == null) {
      _fail(ErrorCodes.qrInvalid, '');
      return;
    }
    _pass = null;
    _setPhase(ScanPhase.verifying);

    // Bước 2: có mạng không
    bool online = await _network.refresh();
    if (!online) {
      _fail(ErrorCodes.networkOffline, '');
      return;
    }

    // Bước 3: gửi mã lên server
    ApiResponse<CheckInPassModel> response = await _attendanceRepository.scan(token);
    if (response.code == ErrorCodes.faceNotRegistered) {
      _setPhase(ScanPhase.needFace);
      return;
    }
    if (!response.status) {
      _fail(response.code, response.message);
      return;
    }
    _pass = response.data;
    session = response.data!.session;

    // Bước 4: chụp khuôn mặt rồi ghi nhận
    await _verifyFace(response.data!);
  }

  Future<void> retryFace() async {
    if (!canRetryFace) return;
    _setPhase(ScanPhase.verifying);
    await _verifyFace(_pass!);
  }

  Future<void> _verifyFace(CheckInPassModel pass) async {
    if (_disposed) return;
    List<double>? face = await captureFace(pass.timeLeft(DateTime.now()));
    if (face == null) {
      if (pass.timeLeft(DateTime.now()) <= Duration.zero) {
        _fail(ErrorCodes.checkinExpired, '');
      } else {
        _fail(ErrorCodes.faceCancelled, '');
      }
      return;
    }

    ApiResponse<AttendanceModel> response = await _attendanceRepository.checkIn(pass.ticket, face);
    if (!response.status) {
      _fail(response.code, response.message);
      return;
    }
    result = response.data;
    _setPhase(ScanPhase.success);
  }

  void _setPhase(ScanPhase value) {
    if (_disposed) return;
    phase = value;
    errorCode = '';
    error = '';
    notifyListeners();
  }

  void _fail(String code, String message) {
    if (_disposed) return;
    phase = ScanPhase.error;
    errorCode = code;
    error = message;
    notifyListeners();
  }

  void reset() {
    _pass = null;
    result = null;
    _setPhase(ScanPhase.idle);
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
