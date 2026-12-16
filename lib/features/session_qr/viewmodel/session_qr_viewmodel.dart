import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/attendance_session_info.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';

/// ViewModel màn QR của giảng viên:
/// - Chọn buổi học theo lịch giảng dạy
/// - Mở / đóng buổi điểm danh qua API backend
/// - Lấy & tự động làm mới mã QR mỗi 60 giây (đồng bộ theo expiresAt của server)
/// - Cập nhật danh sách sinh viên đã điểm danh theo thời gian thực
class SessionQrViewModel extends ChangeNotifier {
  SessionQrViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
  })  : _schedule = schedule,
        _attendance = attendance {
    _attendance.changes.addListener(_onRepositoryChanged);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;

  Timer? _timer;
  StreamSubscription<void>? _watchSub;
  bool _disposed = false;
  bool _fetchingQr = false;
  DateTime? _qrExpiresAt;
  DateTime? _lastNoticeAt;

  List<ClassSession> sessions = const [];
  ClassSession? selected;
  AttendanceSessionStatus sessionStatus = AttendanceSessionStatus.notOpen;
  int attended = 0;
  int rosterSize = 0;
  List<AttendanceRecord> recentAttendees = const [];
  bool loading = true;
  bool busy = false;
  String? error;
  String? qrNotice;
  String token = '';
  int secondsLeft = 60;

  bool get isOpen => sessionStatus == AttendanceSessionStatus.open;
  bool get isClosed => sessionStatus == AttendanceSessionStatus.closed;
  bool get isExpiringSoon => isOpen && secondsLeft > 0 && secondsLeft <= 10;
  String get countdownText => mmss(Duration(seconds: secondsLeft));
  double get progress => (secondsLeft / 60).clamp(0.0, 1.0);

  void _onRepositoryChanged() {
    _refreshSessionData();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final todayList = await _schedule.sessionsOn(now, user);
      final upcomingList = await _schedule.upcoming(user, now, days: 3);
      final seen = <String>{};
      final combined = <ClassSession>[];
      for (final s in [...todayList, ...upcomingList]) {
        if (seen.add(s.id)) combined.add(s);
      }

      ClassSession? pick = selected == null
          ? null
          : combined.where((s) => s.id == selected!.id).cast<ClassSession?>().firstOrNull;
      pick ??= combined.where((s) => s.isOngoing(now)).cast<ClassSession?>().firstOrNull;
      pick ??= combined.where((s) => !s.hasEnded(now)).cast<ClassSession?>().firstOrNull;
      pick ??= combined.isEmpty ? null : combined.first;

      if (_disposed) return;
      sessions = combined;
      selected = pick;
      await _refreshSessionData();
      _startWatching();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> select(ClassSession s) async {
    if (selected?.id == s.id) return;
    selected = s;
    token = '';
    _qrExpiresAt = null;
    qrNotice = null;
    error = null;
    notifyListeners();
    await _refreshSessionData();
    _startWatching();
  }

  void _startWatching() {
    _watchSub?.cancel();
    final s = selected;
    if (s == null) return;
    _watchSub = _attendance.watchSession(s.id).listen((_) {
      if (!_disposed && isOpen) {
        _refreshAttendeesOnly();
      }
    });
  }

  Future<void> _refreshAttendeesOnly() async {
    final s = selected;
    if (s == null) return;
    try {
      final info = await _attendance.sessionStatus(s.id);
      final records = await _attendance.forSession(s.id);
      if (_disposed || selected?.id != s.id) return;
      sessionStatus = info.status;
      attended = info.attendedCount;
      rosterSize = info.rosterSize;
      recentAttendees = records.reversed.toList();
      notifyListeners();
    } catch (_) {
      // Bỏ qua lỗi polling nền để không làm gián đoạn màn hình trình chiếu.
    }
  }

  Future<void> _refreshSessionData() async {
    final s = selected;
    if (s == null) {
      sessionStatus = AttendanceSessionStatus.notOpen;
      attended = 0;
      rosterSize = 0;
      recentAttendees = const [];
      token = '';
      _qrExpiresAt = null;
      notifyListeners();
      return;
    }
    try {
      final info = await _attendance.sessionStatus(s.id);
      final records = await _attendance.forSession(s.id);
      if (_disposed || selected?.id != s.id) return;
      sessionStatus = info.status;
      attended = info.attendedCount;
      rosterSize = info.rosterSize;
      recentAttendees = records.reversed.toList();
      error = null;

      if (sessionStatus == AttendanceSessionStatus.open) {
        await _fetchCurrentQr(announceIfRotated: false);
      } else {
        token = '';
        _qrExpiresAt = null;
        secondsLeft = 60;
      }
      notifyListeners();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
      notifyListeners();
    }
  }

  Future<void> openAttendance() async {
    final s = selected;
    if (s == null || busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final qr = await _attendance.openSession(s.id);
      if (_disposed) return;
      sessionStatus = AttendanceSessionStatus.open;
      _applyQrPayload(qr, announce: true, noticeText: 'Đã mở điểm danh và phát hành mã QR mới.');
      await _refreshAttendeesOnly();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> closeAttendance() async {
    final s = selected;
    if (s == null || busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await _attendance.closeSession(s.id);
      if (_disposed) return;
      sessionStatus = AttendanceSessionStatus.closed;
      token = '';
      _qrExpiresAt = null;
      secondsLeft = 0;
      qrNotice = 'Buổi điểm danh đã đóng. Mọi mã QR trước đó đã hết hiệu lực.';
      _lastNoticeAt = DateTime.now();
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> forceRefreshQr() async {
    final s = selected;
    if (s == null || !isOpen || _fetchingQr) return;
    _fetchingQr = true;
    error = null;
    notifyListeners();
    try {
      final qr = await _attendance.refreshQr(s.id);
      if (_disposed) return;
      _applyQrPayload(qr, announce: true, noticeText: 'Mã QR mới đã được làm mới.');
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
    } finally {
      _fetchingQr = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _fetchCurrentQr({bool announceIfRotated = true}) async {
    final s = selected;
    if (s == null || !isOpen || _fetchingQr) return;
    _fetchingQr = true;
    try {
      final qr = await _attendance.currentQr(s.id);
      if (_disposed || selected?.id != s.id) return;
      final rotated = qr.token != token && token.isNotEmpty;
      _applyQrPayload(
        qr,
        announce: announceIfRotated && (rotated || qr.rotated),
        noticeText: 'Mã QR đã tự động làm mới cho chu kỳ 60 giây tiếp theo.',
      );
    } on AttendanceException catch (e) {
      if (_disposed) return;
      error = e.message;
    } finally {
      _fetchingQr = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _applyQrPayload(
    QrPayload qr, {
    required bool announce,
    required String noticeText,
  }) {
    final offset = qr.serverTime.difference(DateTime.now());
    _qrExpiresAt = qr.expiresAt.subtract(offset);
    token = qr.token;
    secondsLeft = qr.secondsLeft.clamp(1, 60);
    if (announce) {
      qrNotice = noticeText;
      _lastNoticeAt = DateTime.now();
    }
  }

  void _tick() {
    if (_disposed) return;
    if (_lastNoticeAt != null &&
        DateTime.now().difference(_lastNoticeAt!) > const Duration(seconds: 5)) {
      qrNotice = null;
      _lastNoticeAt = null;
    }
    if (!isOpen || _qrExpiresAt == null) {
      notifyListeners();
      return;
    }
    final remaining = _qrExpiresAt!.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      secondsLeft = 0;
      notifyListeners();
      _fetchCurrentQr(announceIfRotated: true);
    } else {
      secondsLeft = remaining.clamp(1, 60);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _watchSub?.cancel();
    _attendance.changes.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
