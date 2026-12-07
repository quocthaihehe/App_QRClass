import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel({
    required this.user,
    required AttendanceRepository attendance,
    required LeaveRepository leaves,
  })  : _attendance = attendance,
        _leaves = leaves {
    _merged = Listenable.merge([attendance.changes, leaves.changes]);
    _merged.addListener(load);
    load();
  }

  final AppUser user;
  final AttendanceRepository _attendance;
  final LeaveRepository _leaves;
  late final Listenable _merged;
  bool _disposed = false;

  List<AttendanceRecord> records = const [];
  int approvedLeaves = 0;
  bool loading = true;

  int get presentCount => records.where((r) => r.status == AttendanceStatus.present).length;
  int get lateCount => records.where((r) => r.status == AttendanceStatus.late).length;

  Future<void> load() async {
    final list = await _attendance.forStudent(user.id);
    final leaves = await _leaves.forStudent(user.id);
    if (_disposed) return;
    records = list;
    approvedLeaves = leaves.where((l) => l.status == LeaveStatus.approved).length;
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _merged.removeListener(load);
    super.dispose();
  }
}
