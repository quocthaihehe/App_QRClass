import 'class_session.dart';

/// Đúng giờ hoặc đi trễ.
enum AttendanceStatus { present, late }

/// Đến sau giờ bắt đầu quá 15 phút thì tính là đi trễ.
const lateAfter = Duration(minutes: 15);

/// Một lần điểm danh của một sinh viên trong một buổi học.
class AttendanceRecord {
  const AttendanceRecord({
    required this.studentId,
    required this.session,
    required this.checkedAt,
  });

  final String studentId; // ai điểm danh
  final ClassSession session; // buổi học nào
  final DateTime checkedAt; // lúc mấy giờ

  /// Tự tính trạng thái từ giờ điểm danh, không cần lưu riêng.
  AttendanceStatus get status {
    final deadline = session.start.add(lateAfter); // hạn cuối để được tính đúng giờ
    return checkedAt.isAfter(deadline) ? AttendanceStatus.late : AttendanceStatus.present;
  }

  bool get isLate => status == AttendanceStatus.late;
}
