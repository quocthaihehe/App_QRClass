import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session_info.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api);
  final ApiClient _api;

  @override
  Listenable get changes => _api;

  @override
  AppUser? get currentUser => _api.currentUser;

  @override
  Future<AppUser> login(String email, String password) async {
    try {
      final res = await _api.post('/api/auth/login', {
        'email': email.trim(),
        'password': password,
        'deviceFingerprint': _api.getOrCreateDeviceFingerprint(),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      });
      final user = AppUser.fromJson(res['user'] as Map<String, dynamic>);
      await _api.saveSession(
        user: user,
        token: res['token'] as String,
        deviceId: res['deviceId'] as String,
        deviceToken: res['deviceToken'] as String,
      );
      return user;
    } on AttendanceException catch (e) {
      throw AuthException(e.message, code: e.code);
    }
  }

  @override
  Future<void> logout() => _api.clearSession();

  @override
  Future<void> resetDemoData() async {
    await _api.post('/api/auth/reset-demo');
    await _api.clearSession();
  }
}

class ApiScheduleRepository implements ScheduleRepository {
  ApiScheduleRepository(this._api);
  final ApiClient _api;

  @override
  Listenable get changes => _api;

  String _ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  @override
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user) async {
    final res = await _api.get('/api/sessions?date=${_ymd(day)}');
    final list = (res['sessions'] as List).cast<Map<String, dynamic>>();
    return list.map(ClassSession.fromJson).toList();
  }

  @override
  Future<ClassSession?> ongoing(AppUser user, DateTime now) async {
    final list = await sessionsOn(now, user);
    for (final s in list) {
      if (s.isOngoing(now)) return s;
    }
    return null;
  }

  @override
  Future<List<ClassSession>> upcoming(AppUser user, DateTime now, {int days = 7}) async {
    final res = await _api.get('/api/sessions?upcoming=1');
    final list = (res['sessions'] as List).cast<Map<String, dynamic>>();
    return list.map(ClassSession.fromJson).toList();
  }

  @override
  Future<ClassSession?> byId(String id) async {
    try {
      final res = await _api.get('/api/sessions/${Uri.encodeComponent(id)}');
      return ClassSession.fromJson(res['session'] as Map<String, dynamic>);
    } on AttendanceException {
      return null;
    }
  }
}

class ApiAttendanceRepository implements AttendanceRepository {
  ApiAttendanceRepository(this._api);
  final ApiClient _api;

  List<AppUser> _cachedRoster = const [];

  @override
  Listenable get changes => _api;

  @override
  Future<List<AppUser>> roster() async => _cachedRoster;

  @override
  Future<bool> isOpen(String sessionId) async {
    final info = await sessionStatus(sessionId);
    return info.status == AttendanceSessionStatus.open;
  }

  @override
  Future<void> setOpen(String sessionId, bool open) async {
    if (open) {
      await openSession(sessionId);
    } else {
      await closeSession(sessionId);
    }
  }

  @override
  Future<AttendanceSessionInfo> sessionStatus(String sessionId) async {
    final res = await _api.get('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/status');
    return AttendanceSessionInfo.fromJson(res);
  }

  @override
  Future<QrPayload> openSession(String sessionId) async {
    final res = await _api.post('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/open');
    _api.markChanged();
    return QrPayload.fromJson(res['qr'] as Map<String, dynamic>);
  }

  @override
  Future<void> closeSession(String sessionId) async {
    await _api.post('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/close');
    _api.markChanged();
  }

  @override
  Future<QrPayload> currentQr(String sessionId) async {
    final res = await _api.get('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/qr');
    return QrPayload.fromJson(res);
  }

  @override
  Future<QrPayload> refreshQr(String sessionId) async {
    final res =
        await _api.post('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/qr/refresh');
    return QrPayload.fromJson(res);
  }

  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
  }) =>
      scanQr(student: student, token: token, sessionId: session.id);

  @override
  Future<AttendanceRecord> scanQr({
    required AppUser student,
    required String token,
    String? sessionId,
  }) async {
    final res = await _api.post('/api/attendance/scan', {
      'token': token,
      if (sessionId != null) 'sessionId': sessionId,
    });
    _api.markChanged();
    return AttendanceRecord.fromJson(res['record'] as Map<String, dynamic>);
  }

  @override
  Stream<void> watchSession(String sessionId) {
    // Poll every 2.5 seconds for real-time lecturer dashboard updates across all platforms.
    return Stream.periodic(const Duration(seconds: 3));
  }

  @override
  Future<List<AttendanceRecord>> forStudent(String studentId) async {
    final res = await _api.get('/api/attendance/my');
    final list = (res['records'] as List).cast<Map<String, dynamic>>();
    return list.map(AttendanceRecord.fromJson).toList();
  }

  @override
  Future<List<AttendanceRecord>> forSession(String sessionId) async {
    final res =
        await _api.get('/api/attendance/sessions/${Uri.encodeComponent(sessionId)}/attendees');
    final rosterList = (res['roster'] as List).cast<Map<String, dynamic>>();
    _cachedRoster = rosterList.map(AppUser.fromJson).toList();
    final recordList = (res['records'] as List).cast<Map<String, dynamic>>();
    return recordList.map(AttendanceRecord.fromJson).toList();
  }

  @override
  Future<void> markManual({
    required ClassSession session,
    required AppUser student,
    required bool present,
  }) async {
    await _api.post('/api/attendance/sessions/${Uri.encodeComponent(session.id)}/manual', {
      'studentId': student.id,
      'present': present,
    });
    _api.markChanged();
  }

  @override
  Future<AppUser?> simulateRandomStudent(ClassSession session) async => null;
}

class ApiLeaveRepository implements LeaveRepository {
  ApiLeaveRepository(this._api);
  final ApiClient _api;

  @override
  Listenable get changes => _api;

  @override
  Future<LeaveRequest> create({
    required AppUser student,
    required ClassSession session,
    required String reason,
    List<String> attachments = const [],
  }) async {
    final res = await _api.post('/api/leaves', {
      'sessionId': session.id,
      'reason': reason.trim(),
      'attachments': attachments,
    });
    _api.markChanged();
    return LeaveRequest.fromJson(res['leave'] as Map<String, dynamic>);
  }

  @override
  Future<List<LeaveRequest>> forStudent(String studentId) async {
    final res = await _api.get('/api/leaves');
    final list = (res['leaves'] as List).cast<Map<String, dynamic>>();
    return list.map(LeaveRequest.fromJson).toList();
  }

  @override
  Future<List<LeaveRequest>> forLecturer(String lecturerId) async {
    final res = await _api.get('/api/leaves');
    final list = (res['leaves'] as List).cast<Map<String, dynamic>>();
    return list.map(LeaveRequest.fromJson).toList();
  }

  @override
  Future<void> review(String id, {required bool approved, String? note}) async {
    await _api.post('/api/leaves/${Uri.encodeComponent(id)}/review', {
      'approved': approved,
      if (note != null) 'note': note,
    });
    _api.markChanged();
  }
}

class ApiFaceRepository implements FaceRepository {
  ApiFaceRepository(this._api);
  final ApiClient _api;

  @override
  Listenable get changes => _api;

  @override
  Future<bool> isRegistered(String userId) async {
    final res = await _api.get('/api/face/status');
    return (res['registered'] as bool?) ?? false;
  }

  @override
  Future<void> register(String userId) async {
    await _api.post('/api/face/register');
    _api.markChanged();
  }

  @override
  Future<bool> verify(String userId) async {
    final res = await _api.post('/api/face/verify');
    return (res['verified'] as bool?) ?? false;
  }

  @override
  Future<void> reset(String userId) async {
    await _api.delete('/api/face');
    _api.markChanged();
  }
}
