import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

/// Màn QR của giảng viên: mở/đóng điểm danh, sinh mã đổi mỗi 60 giây và gửi điểm danh bất ngờ.
class SessionQrViewModel extends ChangeNotifier {
  SessionQrViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    SurpriseCheckRepository? surpriseChecks,
  })  : _schedule = schedule,
        _attendance = attendance,
        _surpriseChecks = surpriseChecks {
    _attendance.changes.addListener(_refreshCounts);
    _surpriseChecks?.changes.addListener(_refreshSurprise);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final SurpriseCheckRepository? _surpriseChecks;
  Timer? _timer;
  bool _disposed = false;

  List<ClassSession> sessions = const [];
  ClassSession? selected;
  bool isOpen = false;
  int attended = 0;
  int rosterSize = 0;
  SurpriseCheck? surpriseCheck;
  bool loading = true;
  String token = '';
  int secondsLeft = 60;
  int surpriseSecondsLeft = 0;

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
    await Future.wait([_refreshCounts(), _refreshSurprise()]);
    loading = false;
    _tick();
  }

  Future<void> select(ClassSession s) async {
    selected = s;
    notifyListeners();
    await Future.wait([_refreshCounts(), _refreshSurprise()]);
    _tick();
  }

  Future<void> toggleOpen() async {
    final s = selected;
    if (s == null) return;
    await _attendance.setOpen(s.id, !isOpen);
  }

  Future<void> triggerSurpriseCheck() async {
    final s = selected;
    final repo = _surpriseChecks;
    if (s == null || repo == null) return;
    surpriseCheck = await repo.trigger(session: s, lecturer: user);
    _tick();
  }

  Future<SurpriseResponse?> simulateSurpriseResponse() async {
    final c = surpriseCheck;
    final repo = _surpriseChecks;
    if (c == null || repo == null) return null;
    return repo.simulateRandomVerification(c.id);
  }

  Future<void> _refreshCounts() async {
    final s = selected;
    if (s == null) {
      isOpen = false;
      attended = 0;
      return;
    }
    final open = await _attendance.isOpen(s.id);
    final records = await _attendance.forSession(s.id);
    final count = records.where((r) => r.isAttended).length;
    final roster = (await _attendance.roster()).length;
    if (_disposed) return;
    isOpen = open;
    attended = count;
    rosterSize = roster;
    notifyListeners();
  }

  Future<void> _refreshSurprise() async {
    final s = selected;
    final repo = _surpriseChecks;
    if (s == null || repo == null) {
      surpriseCheck = null;
      surpriseSecondsLeft = 0;
      return;
    }
    final latest = await repo.latestForSession(s.id);
    if (_disposed) return;
    surpriseCheck = latest;
    surpriseSecondsLeft = latest?.secondsLeft(DateTime.now()) ?? 0;
    notifyListeners();
  }

  void _tick() {
    if (_disposed) return;
    final now = DateTime.now();
    secondsLeft = QrTokenService.secondsLeft(now);
    final s = selected;
    token = (s != null && isOpen) ? QrTokenService.issue(s.id, now) : '';
    surpriseSecondsLeft = surpriseCheck?.secondsLeft(now) ?? 0;
    notifyListeners();
  }

  String get countdownText => mmss(Duration(seconds: secondsLeft));
  bool get isSurpriseActive =>
      surpriseCheck != null && surpriseCheck!.isActive(DateTime.now());

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _attendance.changes.removeListener(_refreshCounts);
    _surpriseChecks?.changes.removeListener(_refreshSurprise);
    super.dispose();
  }
}
