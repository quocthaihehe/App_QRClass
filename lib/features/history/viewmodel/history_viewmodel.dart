import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';

class HistoryViewModel extends LoadViewModel {
  HistoryViewModel({required this.user, required AttendanceRepository attendance})
      : _attendance = attendance {
    _attendance.changes.addListener(load);
    load();
  }

  final AppUser user;
  final AttendanceRepository _attendance;

  List<AttendanceRecord> records = const [];

  /// Buổi mẫu vẫn hiện trong danh sách nhưng không được đếm.
  int count(AttendanceStatus status) => records.where((r) => r.status == status && !r.isDemo).length;

  @override
  Future<bool> fetch() async {
    records = await _attendance.forStudent(user.id);
    return true;
  }

  @override
  void dispose() {
    _attendance.changes.removeListener(load);
    super.dispose();
  }
}
