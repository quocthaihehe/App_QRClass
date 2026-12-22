import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/core/errors/app_error.dart';
import 'package:qrclass/core/network/network_status.dart';
import 'package:qrclass/data/models/app_user.dart';
import 'package:qrclass/data/models/attendance_record.dart';
import 'package:qrclass/data/models/class_session.dart';
import 'package:qrclass/data/repositories/repositories.dart';
import 'package:qrclass/features/scan/viewmodel/scan_viewmodel.dart';

import 'support/mock_seed.dart';
import 'support/qr_token_service.dart';

final _session = ClassSession(
  id: 'MOB301-20261222-0700',
  courseCode: 'MOB301',
  courseName: 'Lập trình thiết bị di động',
  room: 'A2-05.03',
  lecturerId: 'gv1',
  lecturerName: 'Nguyễn Văn An',
  start: DateTime(2026, 12, 22, 7),
  end: DateTime(2026, 12, 22, 9, 30),
);

class _Schedule implements ScheduleRepository {
  @override
  Future<ClassSession?> ongoing(AppUser user, DateTime now) async => _session;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Server giả: khuôn mặt đúng là [1].
class _Attendance implements AttendanceRepository {
  String? scanError;
  Duration life = const Duration(seconds: 60);
  final calls = <String>[];

  @override
  Listenable get changes => ValueNotifier(0);

  @override
  Future<CheckInPass> scan({required AppUser student, required String token}) async {
    calls.add('scan');
    if (scanError != null) throw AttendanceException('', code: scanError!);
    return CheckInPass(ticket: 't', session: _session, expiresAt: DateTime.now().add(life));
  }

  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required CheckInPass pass,
    required List<double> face,
  }) async {
    calls.add('checkIn');
    if (face.first != 1) throw const AttendanceException('', code: ErrorCodes.faceMismatch);
    return AttendanceRecord(
      id: 'a',
      sessionId: _session.id,
      studentId: student.id,
      studentName: student.name,
      courseCode: _session.courseCode,
      courseName: _session.courseName,
      room: _session.room,
      sessionStart: _session.start,
      checkedAt: _session.start,
      status: AttendanceStatus.present,
      manual: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late _Attendance server;
  late List<List<double>?> faces;

  ScanViewModel build() => ScanViewModel(
        user: MockSeed.student,
        schedule: _Schedule(),
        attendance: server,
        network: NetworkStatus.alwaysOnline(),
        captureFace: (_) async => faces.removeAt(0),
      );
  final token = QrTokenService.issue(_session.id, DateTime.now());

  setUp(() {
    server = _Attendance();
    faces = [];
  });

  test('gửi mã trước, chụp mặt sau, rồi mới ghi nhận', () async {
    faces = [
      [1]
    ];
    final vm = build();
    await vm.onScanned(token);
    expect(server.calls, ['scan', 'checkIn']);
    expect(vm.phase, ScanPhase.success);
  });

  test('mã hết hạn thì báo ngay, không mở camera khuôn mặt', () async {
    server.scanError = ErrorCodes.qrExpired;
    final vm = build();
    await vm.onScanned(token);
    expect(vm.phase, ScanPhase.error);
    expect(vm.errorCode, ErrorCodes.qrExpired);
    expect(server.calls, ['scan']);
  });

  test('chưa đăng ký khuôn mặt thì yêu cầu đăng ký, không ghi nhận', () async {
    server.scanError = ErrorCodes.faceNotRegistered;
    final vm = build();
    await vm.onScanned(token);
    expect(vm.phase, ScanPhase.needFace);
    expect(server.calls, ['scan']);
  });

  test('sai mặt thì chụp lại được mà không phải quét lại mã', () async {
    faces = [
      [0],
      null,
      [1]
    ];
    final vm = build();
    await vm.onScanned(token);
    expect(vm.errorCode, ErrorCodes.faceMismatch);
    expect(vm.canRetryFace, isTrue);
    await vm.retryFace();
    expect(vm.errorCode, ErrorCodes.faceCancelled);
    await vm.retryFace();
    expect(vm.phase, ScanPhase.success);
    expect(server.calls, ['scan', 'checkIn', 'checkIn']);
  });

  test('hết 60 giây thì phải quét lại mã', () async {
    server.life = Duration.zero;
    faces = [null];
    final vm = build();
    await vm.onScanned(token);
    expect(vm.errorCode, ErrorCodes.checkinExpired);
    expect(vm.canRetryFace, isFalse);
  });

  test('mã lạ bị chặn ngay trên máy, không gửi lên server', () async {
    final vm = build();
    await vm.onScanned('https://example.com');
    expect(vm.errorCode, ErrorCodes.qrInvalid);
    expect(server.calls, isEmpty);
  });
}
