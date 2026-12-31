import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:qrclass/Models/ApiResponse.dart';
import 'package:qrclass/Models/AttendanceModel.dart';
import 'package:qrclass/Models/ChangeRequestModel.dart';
import 'package:qrclass/Models/CheckInPassModel.dart';
import 'package:qrclass/Models/FaceStatusModel.dart';
import 'package:qrclass/Models/LeaveModel.dart';
import 'package:qrclass/Models/PaperInfoModel.dart';
import 'package:qrclass/Models/QrTicketModel.dart';
import 'package:qrclass/Models/SessionCountModel.dart';
import 'package:qrclass/Models/SessionModel.dart';
import 'package:qrclass/Models/SurpriseCheckModel.dart';
import 'package:qrclass/Models/TeachingLeaveModel.dart';
import 'package:qrclass/Models/UserModel.dart';
import 'package:qrclass/Repository/AppRepositories.dart';
import 'package:qrclass/Repository/AttendanceRepository.dart';
import 'package:qrclass/Repository/AuthRepository.dart';
import 'package:qrclass/Repository/FaceRepository.dart';
import 'package:qrclass/Repository/LeaveRepository.dart';
import 'package:qrclass/Repository/ScheduleRepository.dart';
import 'package:qrclass/Repository/SurpriseRepository.dart';
import 'package:qrclass/Repository/TeachingLeaveRepository.dart';
import 'package:qrclass/Utils/Changes.dart';
import 'package:qrclass/Utils/ErrorCodes.dart';
import 'package:qrclass/Utils/Network/NetworkStatus.dart';

import 'mock_seed.dart';
import 'qr_token_service.dart';

/// Dữ liệu giả nằm trong bộ nhớ, thay cho server khi test giao diện
class MockServer extends Changes {
  UserModel? user;

  /// Buổi đang diễn ra lúc chạy test
  SessionModel session = createSession(DateTime.now().subtract(const Duration(minutes: 5)));
  Set<String> openSessions = {};
  Set<String> faceUsers = {};
  List<AttendanceModel> records = [];
  List<LeaveModel> leaves = [];
  List<TeachingLeaveModel> teachingLeaves = [];
  List<SurpriseCheckModel> checks = [];

  /// Đặt true để mọi API báo lỗi như khi mất mạng
  bool offline = false;

  ApiResponse<T> ok<T>(T data) {
    if (offline) return fail(ErrorCodes.networkOffline, 'Không có kết nối mạng');
    return ApiResponse(status: true, data: data);
  }

  ApiResponse<T> fail<T>(String code, String message) {
    return ApiResponse(status: false, code: code, message: message);
  }

  AppRepositories createRepositories() {
    return AppRepositories(
      network: NetworkStatus(),
      auth: MockAuthRepository(this),
      schedule: MockScheduleRepository(this),
      attendance: MockAttendanceRepository(this),
      surprise: MockSurpriseRepository(this),
      leave: MockLeaveRepository(this),
      teachingLeave: MockTeachingLeaveRepository(this),
      face: MockFaceRepository(this),
    );
  }
}

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  UserModel? get currentUser => server.user;

  @override
  Future<ApiResponse<UserModel>> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (password != MockSeed.password) {
      return server.fail(ErrorCodes.authInvalidCredentials, 'Tài khoản hoặc mật khẩu chưa đúng.');
    }
    server.user = email.startsWith('sv') ? MockSeed.student : MockSeed.lecturer;
    server.ping();
    return server.ok(server.user!);
  }

  @override
  Future<void> logout() async {
    server.user = null;
    server.ping();
  }

  @override
  Future<ApiResponse<List<ChangeRequestModel>>> getDeviceChanges() async => server.ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockScheduleRepository implements ScheduleRepository {
  MockScheduleRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  Future<ApiResponse<List<SessionModel>>> getSessions(DateTime from, DateTime to) async =>
      server.ok([server.session]);

  @override
  Future<ApiResponse<List<SessionModel>>> getSessionsOn(DateTime day) => getSessions(day, day);

  @override
  Future<ApiResponse<SessionModel>> getOngoing(DateTime now) async => server.ok(server.session);

  @override
  Future<ApiResponse<SessionModel>> getSession(String id) async => server.ok(server.session);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockAttendanceRepository implements AttendanceRepository {
  MockAttendanceRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  final ValueListenable<bool> liveConnected = ValueNotifier<bool>(true);

  @override
  Future<ApiResponse<List<UserModel>>> getRoster(String sessionId) async => server.ok(MockSeed.roster);

  @override
  Future<ApiResponse<Map<String, SessionCountModel>>> getCounts(List<String> sessionIds) async {
    Map<String, SessionCountModel> counts = {};
    for (String id in sessionIds) {
      SessionCountModel count = SessionCountModel();
      count.sessionId = id;
      count.attended = recordsOf(id).where((record) => record.isAttended).length;
      count.roster = MockSeed.roster.length;
      counts[id] = count;
    }
    return server.ok(counts);
  }

  @override
  Future<ApiResponse<bool>> getIsOpen(String sessionId) async =>
      server.ok(server.openSessions.contains(sessionId));

  @override
  Future<ApiResponse> openSession(String sessionId) async {
    server.openSessions.add(sessionId);
    server.ping();
    return server.ok(null);
  }

  @override
  Future<ApiResponse> closeSession(String sessionId) async {
    server.openSessions.remove(sessionId);
    server.ping();
    return server.ok(null);
  }

  @override
  Future<ApiResponse<QrTicketModel>> getQr(String sessionId) async =>
      server.ok(QrTokenService.ticket(sessionId, DateTime.now()));

  @override
  Future<ApiResponse<CheckInPassModel>> scan(String token) async {
    if (!server.faceUsers.contains(server.user!.id)) {
      return server.fail(ErrorCodes.faceNotRegistered, 'Bạn chưa đăng ký khuôn mặt.');
    }
    CheckInPassModel pass = CheckInPassModel();
    pass.ticket = server.session.id;
    pass.session = server.session;
    pass.expiresAt = DateTime.now().add(const Duration(seconds: 60));
    return server.ok(pass);
  }

  @override
  Future<ApiResponse<AttendanceModel>> checkIn(String ticket, List<double> face) async =>
      server.ok(record(server.user!, AttendanceStatus.present));

  /// Ghi kết quả của một sinh viên rồi báo cho các màn đang mở
  AttendanceModel record(UserModel student, AttendanceStatus status, {bool manual = false}) {
    AttendanceModel record = AttendanceModel();
    record.id = 'att_${student.id}';
    record.sessionId = server.session.id;
    record.studentId = student.id;
    record.studentName = student.name;
    record.courseName = server.session.courseName;
    record.room = server.session.room;
    record.sessionStart = server.session.start;
    record.checkedAt = DateTime.now();
    record.status = status;
    record.manual = manual;
    if (manual) {
      record.editedByName = MockSeed.lecturer.name;
      record.editedAt = DateTime.now();
    }
    server.records.removeWhere((old) => old.studentId == student.id);
    server.records.add(record);
    server.ping();
    return record;
  }

  List<AttendanceModel> recordsOf(String sessionId) =>
      server.records.where((record) => record.sessionId == sessionId).toList();

  @override
  Future<ApiResponse<List<AttendanceModel>>> getMyAttendance() async {
    if (server.user == null) return server.fail(ErrorCodes.authRequired, 'Hết phiên');
    return server.ok(server.records.where((record) => record.studentId == server.user!.id).toList());
  }

  @override
  Future<ApiResponse<List<AttendanceModel>>> getAttendance(String sessionId) async =>
      server.ok(recordsOf(sessionId));

  @override
  Stream<List<AttendanceModel>> watchSession(String sessionId) {
    late StreamController<List<AttendanceModel>> controller;
    void emit() => controller.add(recordsOf(sessionId));
    controller = StreamController<List<AttendanceModel>>.broadcast(
      onListen: () {
        server.addListener(emit);
        emit();
      },
      onCancel: () => server.removeListener(emit),
    );
    return controller.stream;
  }

  @override
  Future<ApiResponse<AttendanceModel>> markManual(
    String sessionId,
    String studentId,
    AttendanceStatus status,
  ) async {
    UserModel student = MockSeed.roster.firstWhere((user) => user.id == studentId);
    return server.ok(record(student, status, manual: true));
  }

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockSurpriseRepository implements SurpriseRepository {
  MockSurpriseRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  Future<ApiResponse<SurpriseCheckModel>> createCheck(String sessionId) async {
    SurpriseCheckModel check = SurpriseCheckModel();
    check.id = 'sp_${server.checks.length + 1}';
    check.sessionId = sessionId;
    check.courseCode = server.session.courseCode;
    check.courseName = server.session.courseName;
    check.room = server.session.room;
    check.lecturerName = MockSeed.lecturer.name;
    check.createdAt = DateTime.now();
    check.expiresAt = DateTime.now().add(const Duration(seconds: 60));
    server.checks.insert(0, check);
    server.ping();
    return server.ok(check);
  }

  @override
  Future<ApiResponse<SurpriseCheckModel>> getCheck(String id) async =>
      server.ok(server.checks.firstWhere((check) => check.id == id));

  @override
  Future<ApiResponse<List<SurpriseCheckModel>>> getMyChecks() async {
    if (server.user == null) return server.fail(ErrorCodes.authRequired, 'Hết phiên');
    if (!server.user!.isStudent) return server.ok(server.checks);
    return server.ok(server.checks
        .where((check) => check.isActive(DateTime.now()) && check.responseFor(server.user!.id) == null)
        .toList());
  }

  @override
  Future<ApiResponse<List<SurpriseCheckModel>>> getSessionChecks(String sessionId) async =>
      server.ok(server.checks);

  @override
  Future<ApiResponse<SurpriseCheckModel>> verify(String checkId, List<double> face) async {
    SurpriseCheckModel check = server.checks.firstWhere((check) => check.id == checkId);
    if (!check.isActive(DateTime.now())) {
      return server.fail(ErrorCodes.surpriseExpired, 'Đã hết giờ xác thực của lượt này.');
    }
    SurpriseResponseModel response = SurpriseResponseModel();
    response.studentId = server.user!.id;
    response.studentName = server.user!.name;
    response.verifiedAt = DateTime.now();
    response.faceMatched = true;
    check.responses.add(response);
    server.ping();
    return server.ok(check);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockLeaveRepository implements LeaveRepository {
  MockLeaveRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  Future<ApiResponse<List<LeaveModel>>> getLeaves() async => server.ok(List.of(server.leaves));

  @override
  Future<ApiResponse> createLeave(
    String sessionId,
    String reason,
    List<String> images,
    PaperInfoModel info,
  ) async {
    LeaveModel leave = LeaveModel();
    leave.id = 'leave_${server.leaves.length + 1}';
    leave.studentName = MockSeed.student.name;
    leave.studentCode = MockSeed.student.code;
    leave.department = MockSeed.student.department;
    leave.lecturerName = MockSeed.lecturer.name;
    leave.courseCode = server.session.courseCode;
    leave.className = info.className;
    leave.phone = info.phone;
    leave.place = info.place;
    leave.courseName = server.session.courseName;
    leave.sessionStart = server.session.start;
    leave.reason = reason;
    leave.createdAt = DateTime.now();
    server.leaves.add(leave);
    server.ping();
    return server.ok(null);
  }

  Future<ApiResponse> _review(String id, LeaveStatus status, String note) async {
    LeaveModel leave = server.leaves.firstWhere((leave) => leave.id == id);
    leave.status = status;
    leave.note = note;
    leave.reviewedAt = DateTime.now();
    server.ping();
    return server.ok(null);
  }

  @override
  Future<ApiResponse> approveLeave(String id) => _review(id, LeaveStatus.approved, '');

  @override
  Future<ApiResponse> rejectLeave(String id, String note) => _review(id, LeaveStatus.rejected, note);

  @override
  Future<ApiResponse> cancelLeave(String id) async {
    server.leaves.removeWhere((leave) => leave.id == id);
    server.ping();
    return server.ok(null);
  }

  @override
  Future<ApiResponse<Uint8List>> getImage(String path) async => server.fail('NOT_FOUND', 'Không có ảnh');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockTeachingLeaveRepository implements TeachingLeaveRepository {
  MockTeachingLeaveRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  Future<ApiResponse<List<TeachingLeaveModel>>> getLeaves() async =>
      server.ok(List.of(server.teachingLeaves));

  @override
  Future<ApiResponse> createLeave(
    String sessionId,
    String reason,
    DateTime makeupStart,
    String makeupRoom,
    PaperInfoModel info,
  ) async {
    if (server.offline) return server.ok(null);
    TeachingLeaveModel leave = TeachingLeaveModel();
    leave.id = 'teaching_${server.teachingLeaves.length + 1}';
    leave.lecturerName = MockSeed.lecturer.name;
    leave.lecturerCode = MockSeed.lecturer.code;
    leave.department = MockSeed.lecturer.department;
    leave.sessionId = sessionId;
    leave.courseCode = server.session.courseCode;
    leave.courseName = server.session.courseName;
    leave.room = server.session.room;
    leave.sessionStart = server.session.start;
    leave.sessionEnd = server.session.end;
    leave.makeupStart = makeupStart;
    leave.makeupRoom = makeupRoom;
    leave.reason = reason;
    leave.phone = info.phone;
    leave.place = info.place;
    leave.createdAt = DateTime.now();
    server.teachingLeaves.insert(0, leave);
    server.ping();
    return server.ok(null);
  }

  @override
  Future<ApiResponse> deleteLeave(String id) async {
    server.teachingLeaves.removeWhere((leave) => leave.id == id);
    server.ping();
    return server.ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockFaceRepository implements FaceRepository {
  MockFaceRepository(this.server);
  final MockServer server;

  @override
  Changes get changes => server;

  @override
  Future<ApiResponse<FaceStatusModel>> getStatus() async {
    if (server.user == null) return server.fail(ErrorCodes.authRequired, 'Hết phiên');
    FaceStatusModel status = FaceStatusModel();
    status.registered = server.faceUsers.contains(server.user!.id);
    return server.ok(status);
  }

  @override
  Future<ApiResponse<FaceStatusModel>> register(List<double> face) {
    server.faceUsers.add(server.user!.id);
    server.ping();
    return getStatus();
  }

  @override
  Future<ApiResponse<List<ChangeRequestModel>>> getFaceChanges() async => server.ok([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
