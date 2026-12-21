import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../../core/location/location_service.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/geofence.dart';
import '../models/leave_request.dart';
import '../models/qr_token.dart';
import '../models/surprise_check.dart';

/// [code] theo bảng mã lỗi chung (lib/core/errors/app_error.dart).
class AuthException implements Exception {
  const AuthException(this.message, {this.code = ErrorCodes.unknown});
  final String message;
  final String code;
  @override
  String toString() => message;
}

class AttendanceException implements Exception {
  const AttendanceException(this.message, {this.code = ErrorCodes.unknown});
  final String message;
  final String code;
  @override
  String toString() => message;
}

/// Yêu cầu đổi điện thoại của sinh viên, giảng viên xem và duyệt.
class DeviceChangeRequest {
  const DeviceChangeRequest({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentCode,
    required this.createdAt,
  });

  factory DeviceChangeRequest.fromJson(Map<String, dynamic> j) => DeviceChangeRequest(
        id: j['id'] as String,
        studentId: j['studentId'] as String,
        studentName: j['studentName'] as String,
        studentCode: j['studentCode'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
      );

  final String id;
  final String studentId;
  final String studentName;
  final String studentCode;
  final DateTime createdAt;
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

  /// Máy này bị chặn vì tài khoản đã gắn máy khác: gửi yêu cầu đổi máy.
  Future<void> requestDeviceChange(String email, String password);

  /// Giảng viên: yêu cầu đổi máy đang chờ duyệt.
  Future<List<DeviceChangeRequest>> pendingDeviceChanges();

  Future<void> reviewDeviceChange(String id, {required bool approve});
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

  /// Mở hoặc đóng điểm danh. Khi mở, [anchor] là vị trí điện thoại giảng viên:
  /// đủ chính xác thì làm tâm, không có thì server dùng tọa độ phòng học.
  Future<void> setOpen(String sessionId, bool open, {LocationFix? anchor});

  /// Tâm và bán kính hiện tại. Null khi buổi chưa từng mở.
  Future<Geofence?> geofence(String sessionId);

  /// Dời tâm về [anchor], đưa tâm về phòng học ([useRoom]) hoặc đổi bán kính.
  Future<Geofence> updateGeofence(
    String sessionId, {
    LocationFix? anchor,
    bool useRoom = false,
    int? radiusM,
  });

  /// Mã QR hiện tại của buổi đang mở. Bản API lấy từ server, app không giữ khóa ký.
  Future<QrTicket> currentQr(String sessionId);

  /// Ghép trang chiếu trên laptop (mã 6 số hoặc nội dung QR "QRCP|...") vào buổi học.
  Future<void> pairDisplay(String sessionId, String code);
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
    required LocationFix location,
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

  /// Gỡ lượt điểm danh (thường là lượt ngoài vòng): thành vắng và khóa quét lại.
  Future<AttendanceRecord> revoke({
    required ClassSession session,
    required String studentId,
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
