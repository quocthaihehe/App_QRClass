import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/attendance_session_info.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.code = 'AUTH_ERROR'});
  final String message;
  final String code;
  @override
  String toString() => message;
}

class AttendanceException implements Exception {
  const AttendanceException(this.message, {this.code = 'ATTENDANCE_ERROR'});
  final String message;
  final String code;
  @override
  String toString() => message;
}

/// Các interface này là ranh giới giữa ViewModel và nguồn dữ liệu.
/// Hiện dùng bản mock lưu trên máy; sau này thay bằng Firebase hay API thì
/// chỉ viết lớp mới implement lại, ViewModel và View giữ nguyên.
abstract class AuthRepository {
  Listenable get changes;
  AppUser? get currentUser;
  Future<AppUser> login(String email, String password);
  Future<void> logout();
  Future<void> resetDemoData();
}

abstract class ScheduleRepository {
  Listenable get changes;
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user);
  Future<ClassSession?> ongoing(AppUser user, DateTime now);
  Future<List<ClassSession>> upcoming(AppUser user, DateTime now, {int days = 7});
  Future<ClassSession?> byId(String id);
}

abstract class AttendanceRepository {
  Listenable get changes;
  Future<List<AppUser>> roster();
  Future<bool> isOpen(String sessionId);
  Future<void> setOpen(String sessionId, bool open);
  Future<AttendanceSessionInfo> sessionStatus(String sessionId);
  Future<QrPayload> openSession(String sessionId);
  Future<void> closeSession(String sessionId);
  Future<QrPayload> currentQr(String sessionId);
  Future<QrPayload> refreshQr(String sessionId);
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
  });
  Future<AttendanceRecord> scanQr({
    required AppUser student,
    required String token,
    String? sessionId,
  });
  Stream<void> watchSession(String sessionId);
  Future<List<AttendanceRecord>> forStudent(String studentId);
  Future<List<AttendanceRecord>> forSession(String sessionId);
  Future<void> markManual({
    required ClassSession session,
    required AppUser student,
    required bool present,
  });
  Future<AppUser?> simulateRandomStudent(ClassSession session);
}

abstract class LeaveRepository {
  Listenable get changes;
  Future<LeaveRequest> create({
    required AppUser student,
    required ClassSession session,
    required String reason,
    List<String> attachments = const [],
  });
  Future<List<LeaveRequest>> forStudent(String studentId);
  Future<List<LeaveRequest>> forLecturer(String lecturerId);
  Future<void> review(String id, {required bool approved, String? note});
}

abstract class FaceRepository {
  Listenable get changes;
  Future<bool> isRegistered(String userId);
  Future<void> register(String userId);
  Future<bool> verify(String userId);
  Future<void> reset(String userId);
}
