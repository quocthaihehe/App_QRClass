import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

/// Lịch một tuần. Mỗi lần xem chỉ hỏi server hai lần: lịch cả tuần, rồi tình trạng điểm danh.
class ScheduleViewModel extends LoadViewModel {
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

  DateTime weekStart = mondayOf(DateTime.now());
  List<MapEntry<DateTime, List<ClassSession>>> days = const [];
  Map<String, AttendanceStatus> statuses = const {};
  Map<String, SessionCount> counts = const {};

  bool get isThisWeek => sameDay(weekStart, mondayOf(DateTime.now()));
  DateTime get weekEnd => addDays(weekStart, 6);

  void shiftWeek(int delta) => _goTo(addDays(weekStart, 7 * delta));

  void goToThisWeek() => _goTo(mondayOf(DateTime.now()));

  void _goTo(DateTime monday) {
    weekStart = monday;
    days = const [];
    startOver();
  }

  @override
  Future<bool> fetch() async {
    final start = weekStart;
    final sessions = await _schedule.sessionsBetween(start, addDays(start, 6), user);
    var mine = const <String, AttendanceStatus>{};
    var cnt = const <String, SessionCount>{};
    if (user.role == UserRole.student) {
      mine = {for (final r in await _attendance.forStudent(user.id)) r.sessionId: r.status};
    } else {
      cnt = await _attendance.counts([for (final s in sessions) s.id]);
    }
    if (start != weekStart) return false;
    final byDay = <DateTime, List<ClassSession>>{};
    for (final s in sessions) {
      byDay.putIfAbsent(dateOnly(s.start), () => []).add(s);
    }
    days = byDay.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    statuses = mine;
    counts = cnt;
    return true;
  }

  @override
  void dispose() {
    _merged.removeListener(load);
    super.dispose();
  }
}
