import 'package:flutter/foundation.dart';

import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session_info.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../models/qr_token.dart';
import '../repositories/repositories.dart';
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
    return id == null ? null : MockSeed.userById(id);
  }

  @override
  Future<AppUser> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final e = email.trim().toLowerCase();
    for (final a in MockSeed.accounts) {
      if (a.user.email == e && a.password == password) {
        _db.currentUserId = a.user.id;
        _db.commit();
        return a.user;
      }
    }
    throw const AuthException('Email hoặc mật khẩu chưa đúng.');
  }

  @override
  Future<void> logout() async {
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
  Future<bool> isOpen(String sessionId) async => _db.openSessions.contains(sessionId);

  @override
  Future<void> setOpen(String sessionId, bool open) async {
    if (open) {
      _db.openSessions.add(sessionId);
    } else {
      _db.openSessions.remove(sessionId);
    }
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
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final now = DateTime.now();
    if (!_db.openSessions.contains(session.id)) {
      throw const AttendanceException('Giảng viên chưa mở điểm danh cho lớp này.');
    }
    if (session.hasEnded(now)) {
      throw const AttendanceException('Buổi học đã kết thúc.');
    }
    switch (QrTokenService.validate(token, session.id, now)) {
      case QrCheck.invalid:
        throw const AttendanceException('Mã QR không hợp lệ.');
      case QrCheck.expired:
        throw const AttendanceException('Mã QR đã hết hạn, hãy quét mã mới.');
      case QrCheck.valid:
        break;
    }
    if (_has(student.id, session.id)) {
      throw const AttendanceException('Bạn đã điểm danh buổi này rồi.');
    }
    final rec = _record(student, session, now, manual: false);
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
    final list = _db.attendance.where((r) => r.sessionId == sessionId).toList()
      ..sort((a, b) => a.checkedAt.compareTo(b.checkedAt));
    return list;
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

  @override
  Future<AttendanceSessionInfo> sessionStatus(String sessionId) async {
    final open = _db.openSessions.contains(sessionId);
    final count = _db.attendance.where((r) => r.sessionId == sessionId).length;
    return AttendanceSessionInfo(
      sessionId: sessionId,
      status: open ? AttendanceSessionStatus.open : AttendanceSessionStatus.notOpen,
      attendedCount: count,
      rosterSize: MockSeed.roster.length,
      serverTime: DateTime.now(),
    );
  }

  @override
  Future<QrPayload> openSession(String sessionId) async {
    await setOpen(sessionId, true);
    return currentQr(sessionId);
  }

  @override
  Future<void> closeSession(String sessionId) => setOpen(sessionId, false);

  @override
  Future<QrPayload> currentQr(String sessionId) async {
    final now = DateTime.now();
    return QrPayload(
      token: QrTokenService.issue(sessionId, now),
      slot: QrTokenService.slotOf(now),
      issuedAt: now,
      expiresAt: now.add(Duration(seconds: QrTokenService.secondsLeft(now))),
      secondsLeft: QrTokenService.secondsLeft(now),
      rotated: false,
      serverTime: now,
    );
  }

  @override
  Future<QrPayload> refreshQr(String sessionId) => currentQr(sessionId);

  @override
  Future<AttendanceRecord> scanQr({
    required AppUser student,
    required String token,
    String? sessionId,
  }) async {
    final parts = token.split('|');
    final targetId = sessionId ?? (parts.length >= 2 ? parts[1] : '');
    final session = MockSeed.fromId(targetId);
    if (session == null) {
      throw const AttendanceException('Mã QR không hợp lệ.', code: 'INVALID_QR');
    }
    return checkIn(student: student, session: session, token: token);
  }

  @override
  Stream<void> watchSession(String sessionId) => const Stream.empty();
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
    required String reason,
    List<String> attachments = const [],
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final req = LeaveRequest(
      id: newId('leave'),
      studentId: student.id,
      studentName: student.name,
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
  Future<List<LeaveRequest>> forStudent(String studentId) async {
    return _db.leaves.where((l) => l.studentId == studentId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<List<LeaveRequest>> forLecturer(String lecturerId) async {
    return _db.leaves.where((l) => l.lecturerId == lecturerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> review(String id, {required bool approved, String? note}) async {
    final i = _db.leaves.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _db.leaves[i] = _db.leaves[i]
        .review(approved ? LeaveStatus.approved : LeaveStatus.rejected, note: note);
    _db.commit();
  }
}

class MockFaceRepository implements FaceRepository {
  MockFaceRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  @override
  Future<bool> isRegistered(String userId) async => _db.faceUsers.contains(userId);

  @override
  Future<void> register(String userId) async {
    _db.faceUsers.add(userId);
    _db.commit();
  }

  /// Bản mô phỏng: đã đăng ký thì coi như khớp. Bản thật sẽ so embedding trên máy.
  @override
  Future<bool> verify(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    return _db.faceUsers.contains(userId);
  }

  @override
  Future<void> reset(String userId) async {
    _db.faceUsers.remove(userId);
    _db.commit();
  }
}
