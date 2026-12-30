import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/Models/ApiResponse.dart';
import 'package:qrclass/Models/AttendanceModel.dart';
import 'package:qrclass/Models/CheckInPassModel.dart';
import 'package:qrclass/Models/SessionModel.dart';
import 'package:qrclass/Repository/AttendanceRepository.dart';
import 'package:qrclass/Repository/ScheduleRepository.dart';
import 'package:qrclass/Services/Attendance/ScanService.dart';
import 'package:qrclass/Utils/ErrorCodes.dart';
import 'package:qrclass/Utils/Network/NetworkStatus.dart';

import 'support/mock_seed.dart';
import 'support/qr_token_service.dart';

final SessionModel session = createSession(DateTime(2026, 12, 22, 7));

class FakeSchedule implements ScheduleRepository {
  @override
  Future<ApiResponse<SessionModel>> getOngoing(DateTime now) async =>
      ApiResponse(status: true, data: session);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Server giả: khuôn mặt đúng là [1]
class FakeAttendance implements AttendanceRepository {
  String scanError = '';
  Duration life = const Duration(seconds: 60);
  final List<String> calls = [];

  @override
  Future<ApiResponse<CheckInPassModel>> scan(String token) async {
    calls.add('scan');
    if (scanError != '') return ApiResponse(status: false, code: scanError, message: 'lỗi');
    CheckInPassModel pass = CheckInPassModel();
    pass.ticket = 't';
    pass.session = session;
    pass.expiresAt = DateTime.now().add(life);
    return ApiResponse(status: true, data: pass);
  }

  @override
  Future<ApiResponse<AttendanceModel>> checkIn(String ticket, List<double> face) async {
    calls.add('checkIn');
    if (face.first != 1) {
      return ApiResponse(status: false, code: ErrorCodes.faceMismatch, message: 'lỗi');
    }
    return ApiResponse(status: true, data: AttendanceModel());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAttendance server;
  late List<List<double>?> faces;
  final token = QrTokenService.issue(session.id, DateTime.now());

  ScanService create() => ScanService(
        scheduleRepository: FakeSchedule(),
        attendanceRepository: server,
        network: NetworkStatus(),
        captureFace: (limit) async => faces.removeAt(0),
      );

  setUp(() {
    server = FakeAttendance();
    faces = [];
  });

  test('gửi mã trước, chụp mặt sau, rồi mới ghi nhận', () async {
    faces = [
      [1]
    ];
    final service = create();
    await service.onScanned(token);
    expect(server.calls, ['scan', 'checkIn']);
    expect(service.phase, ScanPhase.success);
  });

  test('mã hết hạn thì báo ngay, không mở camera khuôn mặt', () async {
    server.scanError = ErrorCodes.qrExpired;
    final service = create();
    await service.onScanned(token);
    expect(service.phase, ScanPhase.error);
    expect(service.errorCode, ErrorCodes.qrExpired);
    expect(service.errorInfo.title, 'Mã đã hết hạn');
    expect(server.calls, ['scan']);
  });

  test('chưa đăng ký khuôn mặt thì yêu cầu đăng ký, không ghi nhận', () async {
    server.scanError = ErrorCodes.faceNotRegistered;
    final service = create();
    await service.onScanned(token);
    expect(service.phase, ScanPhase.needFace);
    expect(server.calls, ['scan']);
  });

  test('sai mặt thì chụp lại được mà không phải quét lại mã', () async {
    faces = [
      [0],
      null,
      [1]
    ];
    final service = create();
    await service.onScanned(token);
    expect(service.errorCode, ErrorCodes.faceMismatch);
    expect(service.canRetryFace, isTrue);
    await service.retryFace();
    expect(service.errorCode, ErrorCodes.faceCancelled);
    await service.retryFace();
    expect(service.phase, ScanPhase.success);
    expect(server.calls, ['scan', 'checkIn', 'checkIn']);
  });

  test('hết 60 giây thì phải quét lại mã', () async {
    server.life = Duration.zero;
    faces = [null];
    final service = create();
    await service.onScanned(token);
    expect(service.errorCode, ErrorCodes.checkinExpired);
    expect(service.canRetryFace, isFalse);
  });

  test('mã lạ bị chặn ngay trên máy, không gửi lên server', () async {
    final service = create();
    await service.onScanned('https://example.com');
    expect(service.errorCode, ErrorCodes.qrInvalid);
    expect(server.calls, isEmpty);
  });

  test('mất mạng thì báo ngay, bấm quét lại thì về lúc đầu', () async {
    final network = NetworkStatus();
    network.isOnline = false;
    final service = ScanService(
      scheduleRepository: FakeSchedule(),
      attendanceRepository: server,
      network: network,
      captureFace: (limit) async => [1],
    );
    await service.onScanned(token);
    expect(service.errorCode, ErrorCodes.networkOffline);
    expect(server.calls, isEmpty);
    service.reset();
    expect(service.phase, ScanPhase.idle);
    expect(service.errorCode, '');
  });
}
