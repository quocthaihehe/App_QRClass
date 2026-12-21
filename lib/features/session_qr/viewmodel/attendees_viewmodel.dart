import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

enum AttendeeFilter { all, present, late, excused, absent }

class AttendeeRow {
  const AttendeeRow(
    this.student,
    this.record, {
    this.isJustArrived = false,
    this.surpriseResponse,
  });

  final AppUser student;
  final AttendanceRecord? record;
  final bool isJustArrived;
  final SurpriseResponse? surpriseResponse;

  AttendanceStatus get effectiveStatus => record?.status ?? AttendanceStatus.absent;
  bool get present => effectiveStatus.isAttended;
}

class AttendeesViewModel extends ChangeNotifier {
  AttendeesViewModel({
    required this.sessionId,
    required this.lecturer,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required SurpriseCheckRepository surpriseChecks,
  })  : _schedule = schedule,
        _attendance = attendance,
        _surpriseChecks = surpriseChecks {
    _attendanceSub = _attendance.watchSession(sessionId).listen(_onRecords);
    _surpriseSub = _surpriseChecks.watchSessionCheck(sessionId).listen(_onSurprise);
    _attendance.changes.addListener(_refreshSessionMeta);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    load();
  }

  final String sessionId;
  final AppUser lecturer;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final SurpriseCheckRepository _surpriseChecks;

  StreamSubscription<List<AttendanceRecord>>? _attendanceSub;
  StreamSubscription<SurpriseCheck?>? _surpriseSub;
  Timer? _countdownTimer;
  Timer? _liveSimTimer;
  bool _disposed = false;

  ClassSession? session;
  List<AppUser> _roster = const [];
  List<AttendanceRecord> _records = const [];
  List<AttendeeRow> rows = const [];
  AttendeeFilter filter = AttendeeFilter.all;
  bool isOpen = false;
  bool loading = true;

  /// Mô phỏng luồng quét trực tiếp qua WebSocket (cập nhật mỗi ~2 giây).
  bool autoLiveStream = false;
  DateTime? lastSyncedAt;
  final Map<String, DateTime> _justArrivedUntil = {};

  SurpriseCheck? surpriseCheck;
  int surpriseSecondsLeft = 0;

  int get totalCount => rows.length;
  int get attendedCount => rows.where((r) => r.present).length;
  int get onTimeCount =>
      rows.where((r) => r.effectiveStatus == AttendanceStatus.present).length;
  int get lateCount =>
      rows.where((r) => r.effectiveStatus == AttendanceStatus.late).length;
  int get excusedCount =>
      rows.where((r) => r.effectiveStatus == AttendanceStatus.excused).length;
  int get absentCount =>
      rows.where((r) => r.effectiveStatus == AttendanceStatus.absent).length;

  bool get isSurpriseActive =>
      surpriseCheck != null && surpriseCheck!.isActive(DateTime.now());
  int get surpriseVerifiedCount => surpriseCheck?.responses.where((r) => r.faceMatched).length ?? 0;

  List<AttendeeRow> get filteredRows {
    return switch (filter) {
      AttendeeFilter.all => rows,
      AttendeeFilter.present =>
        rows.where((r) => r.effectiveStatus == AttendanceStatus.present).toList(),
      AttendeeFilter.late =>
        rows.where((r) => r.effectiveStatus == AttendanceStatus.late).toList(),
      AttendeeFilter.excused =>
        rows.where((r) => r.effectiveStatus == AttendanceStatus.excused).toList(),
      AttendeeFilter.absent =>
        rows.where((r) => r.effectiveStatus == AttendanceStatus.absent).toList(),
    };
  }

  void setFilter(AttendeeFilter f) {
    filter = f;
    notifyListeners();
  }

  Future<void> load() async {
    final s = await _schedule.byId(sessionId);
    final roster = await _attendance.roster();
    final open = await _attendance.isOpen(sessionId);
    final records = await _attendance.forSession(sessionId);
    final latestSurprise = await _surpriseChecks.latestForSession(sessionId);
    if (_disposed) return;
    session = s;
    _roster = roster;
    isOpen = open;
    _records = records;
    surpriseCheck = latestSurprise;
    surpriseSecondsLeft = latestSurprise?.secondsLeft(DateTime.now()) ?? 0;
    lastSyncedAt = DateTime.now();
    _rebuildRows();
    loading = false;
    notifyListeners();
  }

  Future<void> _refreshSessionMeta() async {
    final open = await _attendance.isOpen(sessionId);
    if (_disposed || open == isOpen) return;
    isOpen = open;
    notifyListeners();
  }

  void _onRecords(List<AttendanceRecord> records) {
    if (_disposed) return;
    final now = DateTime.now();
    final prevAttended = {
      for (final r in _records)
        if (r.isAttended) r.studentId,
    };
    for (final r in records) {
      if (r.isAttended && !r.manual && !prevAttended.contains(r.studentId)) {
        _justArrivedUntil[r.studentId] = now.add(const Duration(seconds: 6));
      }
    }
    _records = records;
    lastSyncedAt = now;
    _rebuildRows();
    notifyListeners();
  }

  void _onSurprise(SurpriseCheck? check) {
    if (_disposed) return;
    surpriseCheck = check;
    surpriseSecondsLeft = check?.secondsLeft(DateTime.now()) ?? 0;
    _rebuildRows();
    notifyListeners();
  }

  void _onTick() {
    if (_disposed) return;
    final now = DateTime.now();
    var changed = false;

    if (surpriseCheck != null) {
      final left = surpriseCheck!.secondsLeft(now);
      if (left != surpriseSecondsLeft) {
        surpriseSecondsLeft = left;
        changed = true;
      }
    }

    final expiredHighlights = _justArrivedUntil.entries
        .where((e) => !now.isBefore(e.value))
        .map((e) => e.key)
        .toList();
    if (expiredHighlights.isNotEmpty) {
      for (final id in expiredHighlights) {
        _justArrivedUntil.remove(id);
      }
      _rebuildRows();
      changed = true;
    }

    if (changed) notifyListeners();
  }

  void _rebuildRows() {
    final now = DateTime.now();
    final byStudent = {for (final r in _records) r.studentId: r};
    rows = [
      for (final u in _roster)
        AttendeeRow(
          u,
          byStudent[u.id],
          isJustArrived: _justArrivedUntil[u.id]?.isAfter(now) ?? false,
          surpriseResponse: surpriseCheck?.responseFor(u.id),
        ),
    ];
  }

  void toggleAutoLiveStream() {
    autoLiveStream = !autoLiveStream;
    _liveSimTimer?.cancel();
    if (autoLiveStream) {
      _liveSimTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
        final picked = await simulateOne();
        if (picked == null && !_disposed) {
          autoLiveStream = false;
          _liveSimTimer?.cancel();
          notifyListeners();
        }
      });
    }
    notifyListeners();
  }

  Future<AttendanceRecord?> setStatus(AppUser student, AttendanceStatus status) async {
    final s = session;
    if (s == null) return null;
    return _attendance.markManual(
      session: s,
      student: student,
      status: status,
      editor: lecturer,
    );
  }

  Future<AppUser?> simulateOne() async {
    final s = session;
    if (s == null) return null;
    return _attendance.simulateRandomStudent(s);
  }

  Future<SurpriseCheck?> triggerSurpriseCheck() async {
    final s = session;
    if (s == null) return null;
    final check = await _surpriseChecks.trigger(session: s, lecturer: lecturer);
    surpriseCheck = check;
    surpriseSecondsLeft = check.secondsLeft(DateTime.now());
    _rebuildRows();
    notifyListeners();
    return check;
  }

  Future<SurpriseResponse?> simulateSurpriseVerification() async {
    final c = surpriseCheck;
    if (c == null) return null;
    return _surpriseChecks.simulateRandomVerification(c.id);
  }

  @override
  void dispose() {
    _disposed = true;
    _attendanceSub?.cancel();
    _surpriseSub?.cancel();
    _countdownTimer?.cancel();
    _liveSimTimer?.cancel();
    _attendance.changes.removeListener(_refreshSessionMeta);
    super.dispose();
  }
}
