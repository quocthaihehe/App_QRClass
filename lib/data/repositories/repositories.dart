import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../models/qr_token.dart';
import '../models/surprise_check.dart';

/// [code] theo bảng mã lỗi chung (lib/core/errors/app_error.dart).
class AuthException extends RepositoryException {
  const AuthException(super.message, {super.code});
}

/// Lỗi của mọi phần còn lại: lịch, điểm danh, khuôn mặt, đơn nghỉ, điểm danh bất ngờ.
class AttendanceException extends RepositoryException {
  const AttendanceException(super.message, {super.code});
}

/// Số người có mặt và sĩ số của một buổi.
typedef SessionCount = ({int attended, int roster});

enum ChangeKind { device, face }

/// Yêu cầu đổi điện thoại hoặc đổi khuôn mặt của sinh viên, giảng viên xem và duyệt.
class ChangeRequest {
  const ChangeRequest({
    required this.kind,
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentCode,
    required this.createdAt,
    this.duplicateOf,
  });

  factory ChangeRequest.fromJson(ChangeKind kind, Map<String, dynamic> j) => ChangeRequest(
        kind: kind,
        id: j['id'] as String,
        studentId: j['studentId'] as String,
        studentName: j['studentName'] as String,
        studentCode: j['studentCode'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
        duplicateOf: j['duplicateOf'] as String?,
      );

  final ChangeKind kind;
  final String id;
  final String studentId;
  final String studentName;
  final String studentCode;
  final DateTime createdAt;

  /// Khuôn mặt gửi lên giống với tài khoản này (họ tên và mã số), null nếu không giống ai.
  final String? duplicateOf;
}

/// Lượt quét đã được chấp nhận, đang chờ xác thực khuôn mặt.
class CheckInPass {
  const CheckInPass({required this.ticket, required this.session, required this.expiresAt});

  final String ticket;
  final ClassSession session;
  final DateTime expiresAt;

  Duration timeLeft(DateTime now) => expiresAt.difference(now);
}

class FaceStatus {
  const FaceStatus({this.registered = false, this.changePending = false});

  final bool registered;

  /// Đã gửi khuôn mặt mới, chờ giảng viên duyệt. Nếu [registered] thì trong lúc chờ vẫn dùng
  /// khuôn mặt cũ; chưa thì phải đợi duyệt xong mới điểm danh được.
  final bool changePending;
}

/// Các interface này là ranh giới giữa ViewModel và nguồn dữ liệu.
/// App dùng bản API (server NestJS), test dùng bản giả trong test/support. Không lấy được dữ liệu thì
/// ném [RepositoryException], không trả danh sách trống.
abstract class AuthRepository {
  Listenable get changes;
  AppUser? get currentUser;
  Future<AppUser> login(String email, String password);
  Future<void> logout();

  /// Máy này bị chặn vì tài khoản đã gắn máy khác: gửi yêu cầu đổi máy.
  Future<void> requestDeviceChange(String email, String password);

  /// Giảng viên: yêu cầu đổi máy đang chờ duyệt.
  Future<List<ChangeRequest>> pendingDeviceChanges();

  Future<void> reviewDeviceChange(String id, {required bool approve});
}

abstract class ScheduleRepository {
  Listenable get changes;
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user);

  /// Các buổi từ [from] đến [to], tính cả hai ngày đầu cuối.
  Future<List<ClassSession>> sessionsBetween(DateTime from, DateTime to, AppUser user);
  Future<ClassSession?> ongoing(AppUser user, DateTime now);
  Future<List<ClassSession>> upcoming(AppUser user, DateTime now, {int days = 7});
  Future<ClassSession?> byId(String id);
}

abstract class AttendanceRepository {
  Listenable get changes;

  /// Danh sách lớp của buổi này (chỉ giảng viên).
  Future<List<AppUser>> roster(String sessionId);

  /// Số có mặt và sĩ số của nhiều buổi trong một lần hỏi (chỉ giảng viên).
  Future<Map<String, SessionCount>> counts(List<String> sessionIds);
  Future<bool> isOpen(String sessionId);
  Future<void> setOpen(String sessionId, bool open);

  /// Mã QR hiện tại của buổi đang mở. Bản API lấy từ server, app không giữ khóa ký.
  Future<QrTicket> currentQr(String sessionId);

  /// Ghép trang chiếu trên laptop (mã 6 số hoặc nội dung QR "QRCP|...") vào buổi học.
  Future<void> pairDisplay(String sessionId, String code);

  /// Bước 1: gửi mã QR ngay khi quét được, lúc mã còn hạn.
  Future<CheckInPass> scan({required AppUser student, required String token});

  /// Bước 2: gửi khuôn mặt. Khớp thì mới ghi nhận điểm danh.
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required CheckInPass pass,
    required List<double> face,
  });
  Future<List<AttendanceRecord>> forStudent(String studentId);
  Future<List<AttendanceRecord>> forSession(String sessionId);

  /// Kết nối trực tiếp với server có đang thông không.
  ValueListenable<bool> get liveConnected;

  /// Luồng cập nhật trực tiếp theo thời gian thực (WebSocket ở backend).
  Stream<List<AttendanceRecord>> watchSession(String sessionId);

  /// Chỉnh tay trạng thái điểm danh (có mặt / vắng / có phép) và ghi lại người sửa + thời điểm.
  Future<AttendanceRecord> markManual({
    required ClassSession session,
    required AppUser student,
    required AttendanceStatus status,
    required AppUser editor,
  });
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
  /// Gửi khuôn mặt vừa chụp, bên giữ dữ liệu tự so khớp.
  Future<SurpriseCheck> submitVerification({
    required String checkId,
    required AppUser student,
    required List<double> face,
  });
  Stream<SurpriseCheck?> watchSessionCheck(String sessionId);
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

  /// Sinh viên rút đơn còn đang chờ duyệt.
  Future<void> cancel(String id);

  /// Nội dung ảnh minh chứng, [path] lấy từ [LeaveRequest.attachments].
  Future<Uint8List> attachment(String path);
}

/// Khuôn mặt là vector 256 số, không phải ảnh. Lỗi trả về là [AttendanceException].
abstract class FaceRepository {
  Listenable get changes;
  Future<FaceStatus> status(String userId);

  /// Lần đầu có hiệu lực ngay, các lần sau phải chờ giảng viên duyệt.
  Future<FaceStatus> register(String userId, List<double> face);
  Future<bool> verify(String userId, List<double> face);

  /// Giảng viên: yêu cầu đổi khuôn mặt đang chờ duyệt.
  Future<List<ChangeRequest>> pendingChanges();
  Future<void> reviewChange(String id, {required bool approve});
}
