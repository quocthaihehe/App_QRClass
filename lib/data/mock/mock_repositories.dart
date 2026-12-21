import 'package:flutter/foundation.dart';

import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../repositories/repositories.dart';
import '../remote/demo_api.dart';
import '../../features/face/data/face_capture.dart';
import 'mock_database.dart';
import 'mock_seed.dart';

const _lateAfter = Duration(minutes: 15);

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  @override
  AppUser? get currentUser {
    final id = _db.currentUserId;
    return id == null || !DemoApi.instance.loggedIn ? null : MockSeed.userById(id);
  }

  @override
  Future<AppUser> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final e = email.trim().toLowerCase();
    for (final a in MockSeed.accounts) {
      if (a.user.email == e && a.password == password) {
        try {
          await DemoApi.instance.login(email, password);
        } on DemoApiException catch (e) {
          throw AuthException(e.message);
        }
        _db.currentUserId = a.user.id;
        _db.commit();
        return a.user;
      }
    }
    throw const AuthException('Email hoặc mật khẩu chưa đúng.');
  }

  @override
  Future<void> logout() async {
    DemoApi.instance.logout();
    _db.currentUserId = null;
    _db.commit();
  }

  @override
  Future<void> resetDemoData() async => _db.reset();
}

class MockScheduleRepository implements ScheduleRepository {
  MockScheduleRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  List<ClassSession> _forUser(List<ClassSession> all, AppUser user) {
    if (user.role == UserRole.student) return all;
    return all.where((s) => s.lecturerId == user.id).toList();
  }

  @override
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user) async =>
      _forUser(MockSeed.forDay(day, DateTime.now()), user);

  @override
  Future<ClassSession?> ongoing(AppUser user, DateTime now) async {
    for (final s in _forUser(MockSeed.forDay(now, now), user)) {
      if (s.isOngoing(now)) return s;
    }
    return null;
  }

  @override
  Future<List<ClassSession>> upcoming(AppUser user, DateTime now, {int days = 7}) async {
    final out = <ClassSession>[];
    final today = dateOnly(now);
    for (var i = 0; i <= days; i++) {
      for (final s in _forUser(MockSeed.forDay(addDays(today, i), now), user)) {
        if (!s.hasEnded(now)) out.add(s);
      }
    }
    return out;
  }

  @override
  Future<ClassSession?> byId(String id) async => MockSeed.fromId(id);
}

class MockAttendanceRepository implements AttendanceRepository {
  MockAttendanceRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  @override
  Future<List<AppUser>> roster() async => MockSeed.roster;

  @override
  Future<bool> isOpen(String sessionId) async {
    final data = await DemoApi.instance.request('GET', '/sessions/$sessionId/state');
    return data['open'] == true;
  }

  @override
  Future<void> setOpen(String sessionId, bool open) async {
    final session = MockSeed.fromId(sessionId);
    if (session == null) throw const AttendanceException('Không tìm thấy buổi học.');
    await DemoApi.instance.request('POST', '/sessions/open', {
      'sessionId': sessionId,
      'courseName': session.courseName,
      'startsAt': session.start.toUtc().toIso8601String(),
      'endsAt': session.end.toUtc().toIso8601String(),
      'open': open,
    });
    _db.commit();
  }

  AttendanceRecord _record(AppUser student, ClassSession s, DateTime at,
      {required bool manual}) {
    return AttendanceRecord(
      id: newId('att'),
      sessionId: s.id,
      studentId: student.id,
      studentName: student.name,
      courseCode: s.courseCode,
      courseName: s.courseName,
      room: s.room,
      sessionStart: s.start,
      checkedAt: at,
      status: at.isAfter(s.start.add(_lateAfter))
          ? AttendanceStatus.late
          : AttendanceStatus.present,
      manual: manual,
      lat: MockDatabase.fakeLat,
      lng: MockDatabase.fakeLng,
    );
  }

  bool _has(String studentId, String sessionId) => _db.attendance
      .any((r) => r.studentId == studentId && r.sessionId == sessionId);

  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
  }) async {
    final now = DateTime.now();
    try {
      await DemoApi.instance.request('POST', '/attendance', {
        'token': token,
        if (FaceCapture.instance.lastVector != null)
          'embedding': FaceCapture.instance.lastVector,
      });
    } on DemoApiException catch (e) {
      throw AttendanceException(e.message);
    } finally {
      FaceCapture.instance.takeVector();
    }
    final rec = _record(student, session, now, manual: false);
    _db.attendance.removeWhere((r) => r.studentId == student.id && r.sessionId == session.id);
    _db.attendance.add(rec);
    _db.commit();
    return rec;
  }

  @override
  Future<List<AttendanceRecord>> forStudent(String studentId) async {
    final list = _db.attendance.where((r) => r.studentId == studentId).toList()
      ..sort((a, b) => b.sessionStart.compareTo(a.sessionStart));
    return list;
  }

  @override
  Future<List<AttendanceRecord>> forSession(String sessionId) async {
    final session = MockSeed.fromId(sessionId);
    if (session == null) return const [];
    final rows = await DemoApi.instance.request('GET', '/sessions/$sessionId/attendance') as List;
    return rows.map((row) {
      final studentId = row['studentId'] as String;
      final at = DateTime.parse(row['checkedAt'] as String).toLocal();
      return AttendanceRecord(
        id: '$sessionId-$studentId',
        sessionId: sessionId,
        studentId: studentId,
        studentName: MockSeed.userById(studentId)?.name ?? studentId,
        courseCode: session.courseCode,
        courseName: session.courseName,
        room: session.room,
        sessionStart: session.start,
        checkedAt: at,
        status: at.isAfter(session.start.add(_lateAfter))
            ? AttendanceStatus.late : AttendanceStatus.present,
        manual: false,
        lat: 0,
        lng: 0,
      );
    }).toList();
  }

  @override
  Future<void> markManual({
    required ClassSession session,
    required AppUser student,
    required bool present,
  }) async {
    if (present) {
      if (_has(student.id, session.id)) return;
      _db.attendance.add(_record(student, session, DateTime.now(), manual: true));
    } else {
      _db.attendance
          .removeWhere((r) => r.studentId == student.id && r.sessionId == session.id);
    }
    _db.commit();
  }

  @override
  Future<AppUser?> simulateRandomStudent(ClassSession session) async {
    final pending =
        MockSeed.roster.where((u) => !_has(u.id, session.id)).toList();
    if (pending.isEmpty) return null;
    final pick = pending[DateTime.now().microsecondsSinceEpoch % pending.length];
    _db.attendance.add(_record(pick, session, DateTime.now(), manual: false));
    _db.commit();
    return pick;
  }
}

class MockLeaveRepository implements LeaveRepository {
  MockLeaveRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  @override
  Future<LeaveRequest> create({
    required AppUser student,
    required ClassSession session,
    required String studentName,
    required String reason,
    List<String> attachments = const [],
  }) async {
    final data = await DemoApi.instance.request('POST', '/leaves', {
      'sessionId': session.id,
      'lecturerId': session.lecturerId,
      'courseName': session.courseName,
      'startsAt': session.start.toUtc().toIso8601String(),
      'endsAt': session.end.toUtc().toIso8601String(),
      'studentName': studentName.trim(),
      'reason': reason.trim(),
    });
    final req = LeaveRequest(
      id: data['id'].toString(),
      studentId: student.id,
      studentName: studentName.trim(),
      lecturerId: session.lecturerId,
      sessionId: session.id,
      courseName: session.courseName,
      sessionStart: session.start,
      reason: reason.trim(),
      status: LeaveStatus.pending,
      createdAt: DateTime.now(),
      attachments: attachments,
    );
    _db.leaves.add(req);
    _db.commit();
    return req;
  }

  @override
  Future<List<LeaveRequest>> forStudent(String studentId) => _fromServer();

  @override
  Future<List<LeaveRequest>> forLecturer(String lecturerId) => _fromServer();

  Future<List<LeaveRequest>> _fromServer() async {
    final rows = await DemoApi.instance.request('GET', '/leaves') as List;
    return rows.map((row) {
      final data = Map<String, dynamic>.from(row as Map);
      final local = _db.leaves.where((e) => e.id == data['id']).firstOrNull;
      data['attachments'] = local?.attachments ?? const <String>[];
      return LeaveRequest.fromJson(data);
    }).toList();
  }

  @override
  Future<void> review(String id, {required bool approved, String? note}) async {
    await DemoApi.instance.request('POST', '/leaves/review', {
      'id': id,
      'approved': approved,
    });
    _db.commit();
  }
}

class MockFaceRepository implements FaceRepository {
  MockFaceRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  @override
  Future<bool> isRegistered(String userId) async {
    final data = await DemoApi.instance.request('GET', '/faces/me');
    return data['registered'] == true;
  }

  @override
  Future<void> register(String userId) async {
    final vector = await FaceCapture.instance.capture();
    if (vector == null) return;
    await DemoApi.instance.request('PUT', '/faces/me', {'embedding': vector});
    FaceCapture.instance.takeVector();
    _db.commit();
  }

  @override
  Future<bool> verify(String userId) async =>
      await FaceCapture.instance.capture() != null;

  @override
  Future<void> reset(String userId) async {
    await DemoApi.instance.request('DELETE', '/faces/me');
    _db.commit();
  }
}
