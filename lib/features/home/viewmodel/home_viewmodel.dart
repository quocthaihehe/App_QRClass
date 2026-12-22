import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/app_activity.dart';
import '../../../core/utils/format.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

class HomeViewModel extends LoadViewModel {
  HomeViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _merged = Listenable.merge([schedule.changes, attendance.changes]);
    _merged.addListener(load);
    AppActivity.foreground.addListener(_refresh);
    // Để buổi đang diễn ra, buổi đã xong tự đổi theo giờ.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  late final Listenable _merged;
  Timer? _timer;

  DateTime _today = dateOnly(DateTime.now());
  late DateTime selectedDay = _today;
  List<ClassSession> sessions = const [];
  ClassSession? ongoing;

  /// Sinh viên: trạng thái điểm danh theo mã buổi.
  Map<String, AttendanceStatus> statuses = const {};

  /// Giảng viên: số có mặt và sĩ số theo mã buổi.
  Map<String, SessionCount> counts = const {};

  List<DateTime> get weekDays {
    final monday = mondayOf(DateTime.now());
    return List.generate(7, (i) => addDays(monday, i));
  }

  bool get isToday => sameDay(selectedDay, DateTime.now());

  void selectDay(DateTime d) {
    final day = dateOnly(d);
    if (sameDay(day, selectedDay)) return;
    selectedDay = day;
    sessions = const [];
    startOver();
  }

  void _refresh() {
    if (AppActivity.foreground.value) load();
  }

  @override
  Future<bool> fetch() async {
    final now = DateTime.now();
    // App mở qua đêm: đang xem "hôm nay" thì chuyển theo ngày mới.
    final today = dateOnly(now);
    if (today != _today) {
      if (selectedDay == _today) selectedDay = today;
      _today = today;
    }
    final day = selectedDay;
    final list = await _schedule.sessionsOn(day, user);
    final on = await _schedule.ongoing(user, now);
    var mine = const <String, AttendanceStatus>{};
    var cnt = const <String, SessionCount>{};
    if (user.role == UserRole.student) {
      mine = {for (final r in await _attendance.forStudent(user.id)) r.sessionId: r.status};
    } else {
      cnt = await _attendance.counts({...list.map((s) => s.id), ?on?.id}.toList());
    }
    if (day != selectedDay) return false;
    sessions = list;
    ongoing = on;
    statuses = mine;
    counts = cnt;
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _merged.removeListener(load);
    AppActivity.foreground.removeListener(_refresh);
    super.dispose();
  }
}
