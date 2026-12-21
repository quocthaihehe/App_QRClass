import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/repositories/repositories.dart';
import '../../../data/remote/demo_api.dart';

/// Màn QR của giảng viên: mở/đóng điểm danh và sinh mã đổi mỗi 60 giây.
class SessionQrViewModel extends ChangeNotifier {
  SessionQrViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _attendance.changes.addListener(_refreshCounts);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  Timer? _timer;
  bool _disposed = false;

  List<ClassSession> sessions = const [];
  ClassSession? selected;
  bool isOpen = false;
  int attended = 0;
  int rosterSize = 0;
  bool loading = true;
  String token = '';
  int secondsLeft = 60;

  Future<void> load() async {
    final now = DateTime.now();
    final list = await _schedule.sessionsOn(now, user);
    ClassSession? pick = selected == null
        ? null
        : list.where((s) => s.id == selected!.id).cast<ClassSession?>().firstOrNull;
    pick ??= list.where((s) => s.isOngoing(now)).cast<ClassSession?>().firstOrNull;
    pick ??= list.where((s) => !s.hasEnded(now)).cast<ClassSession?>().firstOrNull;
    pick ??= list.isEmpty ? null : list.last;
    if (_disposed) return;
    sessions = list;
    selected = pick;
    await _refreshCounts();
    loading = false;
    _tick();
  }

  Future<void> select(ClassSession s) async {
    selected = s;
    notifyListeners();
    await _refreshCounts();
    _tick();
  }

  Future<void> toggleOpen() async {
    final s = selected;
    if (s == null) return;
    await _attendance.setOpen(s.id, !isOpen);
  }

  Future<void> _refreshCounts() async {
    final s = selected;
    if (s == null) {
      isOpen = false;
      attended = 0;
      return;
    }
    final open = await _attendance.isOpen(s.id);
    final count = (await _attendance.forSession(s.id)).length;
    final roster = (await _attendance.roster()).length;
    if (_disposed) return;
    isOpen = open;
    attended = count;
    rosterSize = roster;
    notifyListeners();
  }

  Future<void> _tick() async {
    if (_disposed) return;
    final now = DateTime.now();
    if (now.second % 5 == 0 && selected != null) {
      try { await _refreshCounts(); } catch (_) {}
      if (_disposed) return;
    }
    secondsLeft = QrTokenService.secondsLeft(now);
    final s = selected;
    if (s == null || !isOpen) {
      token = '';
    } else if (token.split('|').length < 3 ||
        token.split('|')[2] != QrTokenService.slotOf(now).toString()) {
      try {
        final data = await DemoApi.instance.request('GET', '/sessions/${s.id}/qr');
        if (_disposed || selected?.id != s.id) return;
        token = data['token'] as String;
      } catch (_) {
        token = '';
      }
    }
    notifyListeners();
  }

  String get countdownText => mmss(Duration(seconds: secondsLeft));

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _attendance.changes.removeListener(_refreshCounts);
    super.dispose();
  }
}
