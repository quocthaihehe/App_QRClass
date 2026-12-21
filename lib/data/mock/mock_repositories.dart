import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../models/qr_token.dart';
import '../models/surprise_check.dart';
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
    throw const AuthException(
      'Email hoặc mật khẩu chưa đúng.',
      code: ErrorCodes.authInvalidCredentials,
    );
  }

  @override
  Future<void> logout() async {
    _db.currentUserId = null;
    _db.commit();
  }

  @override
  Future<void> resetDemoData() async => _db.reset();

  // Bản Mock không gắn thiết bị nên không bao giờ có yêu cầu đổi máy.
  @override
  Future<void> requestDeviceChange(String email, String password) async {
    throw const AuthException(
      'Đổi máy chỉ có khi chạy với server.',
      code: ErrorCodes.validationFailed,
    );
  }

  @override
  Future<List<DeviceChangeRequest>> pendingDeviceChanges() async => const [];

  @override
  Future<void> reviewDeviceChange(String id, {required bool approve}) async {}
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

  @override
  Future<QrTicket> currentQr(String sessionId) async {
    if (!_db.openSessions.contains(sessionId)) {
      throw const AttendanceException(
        'Giảng viên chưa mở điểm danh cho lớp này.',
        code: ErrorCodes.sessionNotOpen,
      );
    }
    return QrTokenService.ticket(sessionId, DateTime.now());
  }

  @override
  Future<void> pairDisplay(String sessionId, String code) async {
    throw const AttendanceException(
      'Trang chiếu cần chạy app với server (API_BASE_URL).',
      code: ErrorCodes.pairingInvalid,
    );
  }

  AttendanceRecord _record(
    AppUser student,
    ClassSession s,
    DateTime at, {
    required bool manual,
    AttendanceStatus? forcedStatus,
    AppUser? editor,
  }) {
    final status = forcedStatus ??
        (at.isAfter(s.start.add(_lateAfter))
            ? AttendanceStatus.late
            : AttendanceStatus.present);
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
      status: status,
      manual: manual,
      lat: MockDatabase.fakeLat,
      lng: MockDatabase.fakeLng,
      editedById: editor?.id,
      editedByName: editor?.name,
      editedAt: editor == null ? null : at,
    );
  }

  int _indexOf(String studentId, String sessionId) =>
      _db.attendance.indexWhere((r) => r.studentId == studentId && r.sessionId == sessionId);

  bool _hasAttended(String studentId, String sessionId) => _db.attendance.any(
        (r) => r.studentId == studentId && r.sessionId == sessionId && r.isAttended,
      );

  List<AttendanceRecord> _sessionRecordsSync(String sessionId) {
    final list = _db.attendance.where((r) => r.sessionId == sessionId).toList()
      ..sort((a, b) => a.checkedAt.compareTo(b.checkedAt));
    return list;
  }

  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final now = DateTime.now();
    if (!_db.openSessions.contains(session.id)) {
      throw const AttendanceException(
        'Giảng viên chưa mở điểm danh cho lớp này.',
        code: ErrorCodes.sessionNotOpen,
      );
    }
    if (session.hasEnded(now)) {
      throw const AttendanceException('Buổi học đã kết thúc.', code: ErrorCodes.sessionEnded);
    }
    switch (QrTokenService.validate(token, session.id, now)) {
      case QrCheck.invalid:
        throw const AttendanceException('Mã QR không hợp lệ.', code: ErrorCodes.qrInvalid);
      case QrCheck.expired:
        throw const AttendanceException(
          'Mã QR đã hết hạn, hãy quét mã mới.',
          code: ErrorCodes.qrExpired,
        );
      case QrCheck.valid:
        break;
    }
    if (_hasAttended(student.id, session.id)) {
      throw const AttendanceException(
        'Bạn đã điểm danh buổi này rồi.',
        code: ErrorCodes.alreadyCheckedIn,
      );
    }
    final rec = _record(student, session, now, manual: false);
    final idx = _indexOf(student.id, session.id);
    if (idx >= 0) {
      _db.attendance[idx] = rec;
    } else {
      _db.attendance.add(rec);
    }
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
  Future<List<AttendanceRecord>> forSession(String sessionId) async =>
      _sessionRecordsSync(sessionId);

  @override
  Stream<List<AttendanceRecord>> watchSession(String sessionId) {
    late StreamController<List<AttendanceRecord>> controller;
    void emit() {
      if (!controller.isClosed) {
        controller.add(_sessionRecordsSync(sessionId));
      }
    }

    controller = StreamController<List<AttendanceRecord>>.broadcast(
      onListen: () {
        _db.addListener(emit);
        emit();
      },
      onCancel: () {
        _db.removeListener(emit);
      },
    );
    return controller.stream;
  }

  @override
  Future<AttendanceRecord> markManual({
    required ClassSession session,
    required AppUser student,
    required AttendanceStatus status,
    required AppUser editor,
  }) async {
    final now = DateTime.now();
    final idx = _indexOf(student.id, session.id);
    late final AttendanceRecord updated;
    if (idx >= 0) {
      updated = _db.attendance[idx].copyWith(
        status: status,
        manual: true,
        editedById: editor.id,
        editedByName: editor.name,
        editedAt: now,
      );
      _db.attendance[idx] = updated;
    } else {
      updated = _record(
        student,
        session,
        now,
        manual: true,
        forcedStatus: status,
        editor: editor,
      );
      _db.attendance.add(updated);
    }
    _db.commit();
    return updated;
  }

  @override
  Future<AppUser?> simulateRandomStudent(ClassSession session) async {
    final pending =
        MockSeed.roster.where((u) => !_hasAttended(u.id, session.id)).toList();
    if (pending.isEmpty) return null;
    final pick = pending[DateTime.now().microsecondsSinceEpoch % pending.length];
    final rec = _record(pick, session, DateTime.now(), manual: false);
    final idx = _indexOf(pick.id, session.id);
    if (idx >= 0) {
      _db.attendance[idx] = rec;
    } else {
      _db.attendance.add(rec);
    }
    _db.commit();
    return pick;
  }
}

class MockSurpriseCheckRepository implements SurpriseCheckRepository {
  MockSurpriseCheckRepository(this._db);
  final MockDatabase _db;

  @override
  Listenable get changes => _db;

  SurpriseCheck? _latestSync(String sessionId) {
    SurpriseCheck? best;
    for (final c in _db.surpriseChecks) {
      if (c.sessionId != sessionId) continue;
      if (best == null || c.createdAt.isAfter(best.createdAt)) {
        best = c;
      }
    }
    return best;
  }

  @override
  Future<SurpriseCheck> trigger({
    required ClassSession session,
    required AppUser lecturer,
    int durationSeconds = SurpriseCheck.defaultDurationSeconds,
  }) async {
    final now = DateTime.now();
    final check = SurpriseCheck(
      id: newId('surp'),
      sessionId: session.id,
      courseCode: session.courseCode,
      courseName: session.courseName,
      room: session.room,
      lecturerId: lecturer.id,
      lecturerName: lecturer.name,
      createdAt: now,
      expiresAt: now.add(Duration(seconds: durationSeconds)),
    );
    _db.surpriseChecks.add(check);
    _db.commit();
    return check;
  }

  @override
  Future<SurpriseCheck?> latestForSession(String sessionId) async =>
      _latestSync(sessionId);

  @override
  Future<SurpriseCheck?> byId(String id) async {
    for (final c in _db.surpriseChecks) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  Future<SurpriseCheck?> activeForStudent(AppUser student, DateTime now) async {
    final active = _db.surpriseChecks
        .where((c) => c.isActive(now) && !c.hasVerified(student.id))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return active.isEmpty ? null : active.first;
  }

  @override
  Future<List<SurpriseCheck>> forLecturer(String lecturerId) async {
    final list = _db.surpriseChecks
        .where((c) => c.lecturerId == lecturerId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<SurpriseCheck> submitVerification({
    required String checkId,
    required AppUser student,
    required bool faceMatched,
  }) async {
    final idx = _db.surpriseChecks.indexWhere((c) => c.id == checkId);
    if (idx < 0) {
      throw const AttendanceException('Không tìm thấy lượt điểm danh bất ngờ.');
    }
    final current = _db.surpriseChecks[idx];
    final now = DateTime.now();
    if (!current.isActive(now)) {
      throw const AttendanceException('Đã quá thời hạn 60 giây của lượt điểm danh bất ngờ.');
    }
    if (!faceMatched) {
      throw const AttendanceException('Khuôn mặt không khớp, vui lòng thử lại.');
    }
    final updated = current.withResponse(
      SurpriseResponse(
        studentId: student.id,
        studentName: student.name,
        verifiedAt: now,
        faceMatched: true,
      ),
    );
    _db.surpriseChecks[idx] = updated;
    _db.commit();
    return updated;
  }

  @override
  Stream<SurpriseCheck?> watchSessionCheck(String sessionId) {
    late StreamController<SurpriseCheck?> controller;
    void emit() {
      if (!controller.isClosed) {
        controller.add(_latestSync(sessionId));
      }
    }

    controller = StreamController<SurpriseCheck?>.broadcast(
      onListen: () {
        _db.addListener(emit);
        emit();
      },
      onCancel: () {
        _db.removeListener(emit);
      },
    );
    return controller.stream;
  }

  @override
  Future<SurpriseResponse?> simulateRandomVerification(String checkId) async {
    final idx = _db.surpriseChecks.indexWhere((c) => c.id == checkId);
    if (idx < 0) return null;
    final current = _db.surpriseChecks[idx];
    final now = DateTime.now();
    if (!current.isActive(now)) return null;
    final pending = MockSeed.roster
        .where((u) => !current.hasVerified(u.id))
        .toList();
    if (pending.isEmpty) return null;
    final pick = pending[now.microsecondsSinceEpoch % pending.length];
    final resp = SurpriseResponse(
      studentId: pick.id,
      studentName: pick.name,
      verifiedAt: now,
      faceMatched: true,
    );
    _db.surpriseChecks[idx] = current.withResponse(resp);
    _db.commit();
    return resp;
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
