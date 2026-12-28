import '../../../core/utils/base_view_model.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/leave_repository.dart';
import '../../../data/repositories/schedule_repository.dart';

/// Một dòng trong danh sách lớp.
class AttendeeRow {
  const AttendeeRow(this.student, this.record, this.onLeave);

  final AppUser student;
  final AttendanceRecord? record; // null là chưa điểm danh
  final bool onLeave; // đơn nghỉ buổi này đã được duyệt

  bool get present => record != null;
}

/// Dữ liệu của màn danh sách điểm danh (giảng viên).
class AttendeesViewModel extends BaseViewModel {
  AttendeesViewModel(String sessionId, ScheduleRepository schedule, this._attendance,
      this._leaves, this._notifier)
      : session = schedule.byId(sessionId) {
    _notifier.addListener(load);
    load();
  }

  final ClassSession? session;
  final AttendanceRepository _attendance;
  final LeaveRepository _leaves;
  final DataNotifier _notifier;

  List<AttendeeRow> rows = []; // mỗi sinh viên một dòng
  bool loading = true;
  String? error;

  int get presentCount => rows.where((row) => row.present).length;

  Future<void> load() async {
    final current = session;
    if (current == null) return;
    try {
      final records = await _attendance.forSession(current.id);
      final leaves = await _leaves.all();
      // Tra nhanh theo id sinh viên: ai đã điểm danh, ai được nghỉ
      final recordOf = {for (final record in records) record.studentId: record};
      final onLeave = {
        for (final leave in leaves)
          if (leave.isApproved && leave.sessionId == current.id) leave.studentId,
      };
      rows = [
        for (final student in _attendance.roster)
          AttendeeRow(student, recordOf[student.id], onLeave.contains(student.id)),
      ];
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Điểm danh tay cho một sinh viên.
  Future<void> setPresent(AppUser student, bool present) =>
      _attendance.mark(session!, student, present: present);

  /// Giả lập một bạn chưa có mặt vừa quét mã. Cả lớp có mặt rồi thì trả về null.
  Future<AppUser?> simulateOne() async {
    final waiting = [
      for (final row in rows)
        if (!row.present && !row.onLeave) row.student,
    ];
    if (waiting.isEmpty) return null;
    waiting.shuffle(); // xáo trộn để chọn ngẫu nhiên
    await _attendance.mark(session!, waiting.first, present: true, simulated: true);
    return waiting.first;
  }

  @override
  void dispose() {
    _notifier.removeListener(load);
    super.dispose();
  }
}
