import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../models/surprise_check.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AttendanceException implements Exception {
  const AttendanceException(this.message);
  final String message;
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
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
  });
  Future<List<AttendanceRecord>> forStudent(String studentId);
  Future<List<AttendanceRecord>> forSession(String sessionId);

  /// Luồng cập nhật trực tiếp theo thời gian thực (WebSocket ở backend).
  Stream<List<AttendanceRecord>> watchSession(String sessionId);

  /// Chỉnh tay trạng thái điểm danh (có mặt / vắng / có phép) và ghi lại người sửa + thời điểm.
  Future<AttendanceRecord> markManual({
    required ClassSession session,
    required AppUser student,
    required AttendanceStatus status,
    required AppUser editor,
  });

  Future<AppUser?> simulateRandomStudent(ClassSession session);
}

abstract class SurpriseCheckRepository {
  Listenable get changes;
  Future<SurpriseCheck> trigger({
    required ClassSession session,
    required AppUser lecturer,
    int durationSeconds = SurpriseCheck.defaultDurationSeconds,
  });
  Future<SurpriseCheck?> latestForSession(String sessionId);
  Future<SurpriseCheck?> byId(String id);
  Future<SurpriseCheck?> activeForStudent(AppUser student, DateTime now);
  Future<List<SurpriseCheck>> forLecturer(String lecturerId);
  Future<SurpriseCheck> submitVerification({
    required String checkId,
    required AppUser student,
    required bool faceMatched,
  });
  Stream<SurpriseCheck?> watchSessionCheck(String sessionId);
  Future<SurpriseResponse?> simulateRandomVerification(String checkId);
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
