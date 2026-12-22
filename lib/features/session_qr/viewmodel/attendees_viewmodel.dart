import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/viewmodel/load_view_model.dart';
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

class AttendeesViewModel extends LoadViewModel {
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

  ClassSession? session;
  List<AppUser> _roster = const [];
  List<AttendanceRecord> _records = const [];
  List<AttendeeRow> rows = const [];
  AttendeeFilter filter = AttendeeFilter.all;
  bool isOpen = false;

  /// Đang gửi thay đổi trạng thái, để không bấm hai lần.
  bool saving = false;

  DateTime? lastSyncedAt;
  final Map<String, DateTime> _justArrivedUntil = {};

  SurpriseCheck? surpriseCheck;

  /// Đếm ngược riêng, để mỗi giây chỉ vẽ lại con số chứ không dựng lại cả danh sách.
  final ValueNotifier<int> surpriseLeft = ValueNotifier<int>(0);

  /// Kết nối trực tiếp với server có đang thông không.
  ValueListenable<bool> get live => _attendance.liveConnected;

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

  /// Chỉ gửi điểm danh bất ngờ được trong giờ học.
  bool get inClass => session?.isOngoing(DateTime.now()) ?? false;

  void setFilter(AttendeeFilter f) {
    filter = f;
    notify();
  }

  @override
  Future<bool> fetch() async {
    final s = await _schedule.byId(sessionId);
    if (s == null) {
      throw const AttendanceException('Không tìm thấy buổi học này.', code: ErrorCodes.sessionNotFound);
    }
    final roster = await _attendance.roster(sessionId);
    final open = await _attendance.isOpen(sessionId);
    final records = await _attendance.forSession(sessionId);
    final latest = await _surpriseChecks.latestForSession(sessionId);
    if (disposed) return false;
    session = s;
    _roster = roster;
    isOpen = open;
    _records = records;
    surpriseCheck = latest;
    surpriseLeft.value = latest?.secondsLeft(DateTime.now()) ?? 0;
    lastSyncedAt = DateTime.now();
    _rebuildRows();
    return true;
  }

  Future<void> _refreshSessionMeta() async {
    // Lần tải trước bị lỗi, giờ có mạng lại: tải cả màn.
    if (loadError != null) return load();
    try {
      final open = await _attendance.isOpen(sessionId);
      if (disposed || open == isOpen) return;
      isOpen = open;
      notify();
    } on RepositoryException {
      // Mất mạng: giữ trạng thái đang hiện, nối lại được thì hỏi lại.
    }
  }

  void _onRecords(List<AttendanceRecord> records) {
    if (disposed) return;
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
    notify();
  }

  void _onSurprise(SurpriseCheck? check) {
    if (disposed) return;
    surpriseCheck = check;
    surpriseLeft.value = check?.secondsLeft(DateTime.now()) ?? 0;
    _rebuildRows();
    notify();
  }

  void _onTick() {
    if (disposed) return;
    final now = DateTime.now();
    var changed = false;

    final wasRunning = surpriseLeft.value > 0;
    surpriseLeft.value = surpriseCheck?.secondsLeft(now) ?? 0;
    if (wasRunning != surpriseLeft.value > 0) changed = true;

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

    if (changed) notify();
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

  /// Sửa tay trạng thái. Trả câu báo lỗi nếu không lưu được.
  Future<String?> setStatus(AppUser student, AttendanceStatus status) async {
    final s = session;
    if (s == null || saving) return null;
    saving = true;
    try {
      final record = await _attendance.markManual(
        session: s,
        student: student,
        status: status,
        editor: lecturer,
      );
      // Hiện ngay, không đợi bảng trực tiếp gửi về.
      _records = [
        for (final r in _records)
          if (r.studentId != student.id) r,
        record,
      ];
      _rebuildRows();
      return null;
    } on RepositoryException catch (e) {
      return describeLoadError(e);
    } finally {
      saving = false;
      notify();
    }
  }

  /// Gửi điểm danh bất ngờ. Trả câu báo lỗi nếu không gửi được.
  Future<String?> triggerSurpriseCheck() async {
    final s = session;
    if (s == null) return null;
    try {
      _onSurprise(await _surpriseChecks.trigger(session: s, lecturer: lecturer));
      return null;
    } on RepositoryException catch (e) {
      return describeLoadError(e);
    }
  }

  @override
  void dispose() {
    _attendanceSub?.cancel();
    _surpriseSub?.cancel();
    _countdownTimer?.cancel();
    _attendance.changes.removeListener(_refreshSessionMeta);
    surpriseLeft.dispose();
    super.dispose();
  }
}
