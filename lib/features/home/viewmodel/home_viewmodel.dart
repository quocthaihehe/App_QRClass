import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _merged = Listenable.merge([schedule.changes, attendance.changes]);
    _merged.addListener(load);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => load());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  late final Listenable _merged;
  Timer? _timer;
  bool _disposed = false;

  DateTime selectedDay = dateOnly(DateTime.now());
  List<ClassSession> sessions = const [];
  ClassSession? ongoing;
  Map<String, bool> checkedIn = {};
  Set<String> lateIds = {};
  Map<String, int> counts = {};
  int rosterSize = 0;
  bool loading = true;

  List<DateTime> get weekDays {
    final monday = mondayOf(DateTime.now());
    return List.generate(7, (i) => addDays(monday, i));
  }

  bool get isToday => sameDay(selectedDay, DateTime.now());

  void selectDay(DateTime d) {
    selectedDay = dateOnly(d);
    notifyListeners();
    load();
  }

  Future<void> load() async {
    final now = DateTime.now();
    final list = await _schedule.sessionsOn(selectedDay, user);
    final on = await _schedule.ongoing(user, now);
    final checked = <String, bool>{};
    final cnt = <String, int>{};
    var late = <String>{};
    var roster = rosterSize;

    final ids = <ClassSession>[...list, if (on != null) on];
    if (user.role == UserRole.student) {
      final mine = await _attendance.forStudent(user.id);
      final done = mine.map((e) => e.sessionId).toSet();
      late = mine.where((e) => e.status == AttendanceStatus.late).map((e) => e.sessionId).toSet();
      for (final s in ids) {
        checked[s.id] = done.contains(s.id);
      }
    } else {
      for (final s in ids) {
        cnt[s.id] = (await _attendance.forSession(s.id)).length;
      }
      // Sĩ số chỉ có sau khi đã tải danh sách của ít nhất một buổi.
      if (ids.isNotEmpty) roster = (await _attendance.roster()).length;
    }

    if (_disposed) return;
    sessions = list;
    ongoing = on;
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
    _timer?.cancel();
    _merged.removeListener(load);
    super.dispose();
  }
}
