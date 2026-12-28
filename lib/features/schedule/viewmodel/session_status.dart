import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/leave_repository.dart';

/// Tính nhãn trạng thái của buổi học ("Có mặt", "Vắng", "5/12"...).
/// Trang chủ và Lịch học dùng chung lớp này.
class SessionStatus {
  SessionStatus(this._user, this._attendance, this._leaves);

  final AppUser _user;
  final AttendanceRepository _attendance;
  final LeaveRepository _leaves;

  Set<String> _attended = {}; // sinh viên: mã các buổi đã có mặt
  Set<String> _onLeave = {}; // sinh viên: mã các buổi được duyệt nghỉ
  final Map<String, int> _counts = {}; // giảng viên: mã buổi -> số người có mặt

  /// Tải dữ liệu cần thiết cho các buổi học đang hiện trên màn hình.
  Future<void> load(List<ClassSession> sessions) async {
    if (_user.isStudent) {
      final history = await _attendance.history(_user);
      final leaves = await _leaves.all();
      _attended = {for (final record in history) record.session.id};
      _onLeave = {
        for (final leave in leaves)
          if (leave.isApproved) leave.sessionId,
      };
    } else {
      for (final session in sessions) {
        final records = await _attendance.forSession(session.id);
        _counts[session.id] = records.length; // đếm số người có mặt
      }
    }
  }

  bool isAttended(ClassSession session) => _attended.contains(session.id);

  /// Số người có mặt trên sĩ số, ví dụ "5/12".
  String countText(ClassSession session) =>
      '${_counts[session.id] ?? 0}/${_attendance.roster.length}';

  /// Nhãn nhỏ hiện bên phải mỗi buổi học.
  StatusChip chip(ClassSession session) {
    final now = DateTime.now();
    if (_user.isStudent) {
      if (isAttended(session)) return const StatusChip(label: 'Có mặt', tone: ChipTone.success);
      if (_onLeave.contains(session.id)) {
        return const StatusChip(label: 'Có phép', tone: ChipTone.accent);
      }
      if (session.hasEnded(now)) return const StatusChip(label: 'Vắng', tone: ChipTone.danger);
      if (session.isOngoing(now)) {
        return const StatusChip(label: 'Chưa điểm danh', tone: ChipTone.warning);
      }
      return const StatusChip(label: 'Sắp tới');
    }
    // Từ đây là giảng viên
    if (session.isUpcoming(now)) return const StatusChip(label: 'Sắp tới');
    return StatusChip(
      label: countText(session),
      tone: session.isOngoing(now) ? ChipTone.accent : ChipTone.neutral,
    );
  }
}
