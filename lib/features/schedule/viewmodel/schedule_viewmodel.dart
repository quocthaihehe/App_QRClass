import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

class ScheduleViewModel extends ChangeNotifier {
  ScheduleViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _merged = Listenable.merge([schedule.changes, attendance.changes]);
    _merged.addListener(load);
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  late final Listenable _merged;
  bool _disposed = false;

  DateTime weekStart = mondayOf(DateTime.now());
  List<MapEntry<DateTime, List<ClassSession>>> days = const [];
  Map<String, bool> checkedIn = {};
  Set<String> lateIds = {};
  Map<String, int> counts = {};
  int rosterSize = 0;
  bool loading = true;

  bool get isThisWeek => sameDay(weekStart, mondayOf(DateTime.now()));
  DateTime get weekEnd => addDays(weekStart, 6);

  void shiftWeek(int delta) {
    weekStart = addDays(weekStart, 7 * delta);
    notifyListeners();
    load();
  }

  void goToThisWeek() {
    weekStart = mondayOf(DateTime.now());
    notifyListeners();
    load();
  }

  Future<void> load() async {
    final start = weekStart;
    final result = <MapEntry<DateTime, List<ClassSession>>>[];
    final checked = <String, bool>{};
    final cnt = <String, int>{};
    var late = <String>{};
    var roster = rosterSize;

    Set<String> done = <String>{};
    if (user.role == UserRole.student) {
      final mine = await _attendance.forStudent(user.id);
      done = mine.map((e) => e.sessionId).toSet();
      late = mine.where((e) => e.status == AttendanceStatus.late).map((e) => e.sessionId).toSet();
    }

    for (var i = 0; i < 7; i++) {
      final day = addDays(start, i);
      final list = await _schedule.sessionsOn(day, user);
      if (list.isEmpty) continue;
      result.add(MapEntry(day, list));
      for (final s in list) {
        if (user.role == UserRole.student) {
          checked[s.id] = done.contains(s.id);
        } else {
          cnt[s.id] = (await _attendance.forSession(s.id)).length;
        }
      }
    }

    // Sĩ số chỉ có sau khi đã tải danh sách của ít nhất một buổi.
    if (user.role != UserRole.student && cnt.isNotEmpty) {
      roster = (await _attendance.roster()).length;
    }

    if (_disposed || start != weekStart) return;
    days = result;
    checkedIn = checked;
    lateIds = late;
    counts = cnt;
    rosterSize = roster;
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
