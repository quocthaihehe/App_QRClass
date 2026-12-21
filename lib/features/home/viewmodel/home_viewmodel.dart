import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    SurpriseCheckRepository? surpriseChecks,
  })  : _schedule = schedule,
        _attendance = attendance,
        _surpriseChecks = surpriseChecks {
    _merged = Listenable.merge([
      schedule.changes,
      attendance.changes,
      ?surpriseChecks?.changes,
    ]);
    _merged.addListener(load);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => load());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final SurpriseCheckRepository? _surpriseChecks;
  late final Listenable _merged;
  Timer? _timer;
  bool _disposed = false;

  DateTime selectedDay = dateOnly(DateTime.now());
  List<ClassSession> sessions = const [];
  ClassSession? ongoing;
  Map<String, bool> checkedIn = {};
  Map<String, int> counts = {};
  int rosterSize = 0;
  SurpriseCheck? activeSurprise;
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
    var roster = rosterSize;
    SurpriseCheck? surprise;

    final ids = <ClassSession>[...list, ?on];
    if (user.role == UserRole.student) {
      final mine = await _attendance.forStudent(user.id);
      final done = mine.where((e) => e.isAttended).map((e) => e.sessionId).toSet();
      for (final s in ids) {
        checked[s.id] = done.contains(s.id);
      }
      if (_surpriseChecks != null) {
        surprise = await _surpriseChecks.activeForStudent(user, now);
      }
    } else {
      roster = (await _attendance.roster()).length;
      for (final s in ids) {
        cnt[s.id] = (await _attendance.forSession(s.id))
            .where((r) => r.isAttended)
            .length;
      }
      if (on != null && _surpriseChecks != null) {
        final latest = await _surpriseChecks.latestForSession(on.id);
        if (latest != null && latest.isActive(now)) {
          surprise = latest;
        }
      }
    }

    if (_disposed) return;
    sessions = list;
    ongoing = on;
    checkedIn = checked;
    counts = cnt;
    rosterSize = roster;
    activeSurprise = surprise;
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
