import '../../../core/utils/base_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/leave_repository.dart';

/// Dữ liệu của màn lịch sử điểm danh (sinh viên).
class HistoryViewModel extends BaseViewModel {
  HistoryViewModel(this.user, this._attendance, this._leaves) {
    load();
  }

  final AppUser user;
  final AttendanceRepository _attendance;
  final LeaveRepository _leaves;

  List<AttendanceRecord> records = []; // các lần điểm danh
  int approvedLeaves = 0; // số đơn nghỉ đã được duyệt
  bool loading = true;
  String? error;

  int get lateCount => records.where((r) => r.isLate).length; // số lần đi trễ
  int get presentCount => records.length - lateCount; // số lần đúng giờ

  Future<void> load() async {
    try {
      records = await _attendance.history(user);
      final leaves = await _leaves.all();
      approvedLeaves = leaves.where((l) => l.isApproved).length;
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }
}
