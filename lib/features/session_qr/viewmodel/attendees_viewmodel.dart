import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

class AttendeeRow {
  const AttendeeRow(this.student, this.record);
  final AppUser student;
  final AttendanceRecord? record;
  bool get present => record != null;
}

class AttendeesViewModel extends ChangeNotifier {
  AttendeesViewModel({
    required this.sessionId,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _attendance.changes.addListener(load);
    load();
  }

  final String sessionId;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  bool _disposed = false;

  ClassSession? session;
  List<AttendeeRow> rows = const [];
  bool loading = true;

  int get presentCount => rows.where((r) => r.present).length;

  Future<void> load() async {
    final s = await _schedule.byId(sessionId);
    final roster = await _attendance.roster();
    final records = await _attendance.forSession(sessionId);
    final byStudent = {for (final r in records) r.studentId: r};
    if (_disposed) return;
    session = s;
    rows = [for (final u in roster) AttendeeRow(u, byStudent[u.id])];
    loading = false;
    notifyListeners();
  }

  Future<void> setPresent(AppUser student, bool present) async {
    final s = session;
    if (s == null) return;
    await _attendance.markManual(session: s, student: student, present: present);
  }

  Future<AppUser?> simulateOne() async {
    final s = session;
    if (s == null) return null;
    return _attendance.simulateRandomStudent(s);
  }

  @override
  void dispose() {
    _disposed = true;
    _attendance.changes.removeListener(load);
    super.dispose();
  }
}
