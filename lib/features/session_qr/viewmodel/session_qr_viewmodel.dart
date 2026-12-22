import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/utils/app_activity.dart';
import '../../../core/utils/format.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

/// Màn QR của giảng viên: mở/đóng điểm danh, ghép trang chiếu trên laptop,
/// hiện mã dự phòng trên điện thoại và gửi điểm danh bất ngờ.
///
/// Mã QR lấy từ repository (bản API do server ký), app không tự ký mã.
/// Hai số đếm ngược là [ValueNotifier] riêng, để mỗi giây chỉ vẽ lại con số, không vẽ lại cả màn.
class SessionQrViewModel extends LoadViewModel {
  SessionQrViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required SurpriseCheckRepository surpriseChecks,
  })  : _schedule = schedule,
        _attendance = attendance,
        _surpriseChecks = surpriseChecks {
    _merged = Listenable.merge([schedule.changes, attendance.changes, surpriseChecks.changes]);
    _merged.addListener(load);
    AppActivity.foreground.addListener(_onForeground);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final SurpriseCheckRepository _surpriseChecks;
  late final Listenable _merged;
  Timer? _timer;
  StreamSubscription<List<AttendanceRecord>>? _liveSub;
  String? _liveSessionId;
  bool _fetchingQr = false;
  DateTime _loadedDay = dateOnly(DateTime.now());

  List<ClassSession> sessions = const [];
  ClassSession? selected;
  bool isOpen = false;
  int attended = 0;
  int rosterSize = 0;
  SurpriseCheck? surpriseCheck;
  bool busy = false;

  /// Màn này có đang hiện không. Đang ở thẻ khác thì không cần lấy mã mới,
  /// trang chiếu vẫn được server cấp mã riêng.
  bool visible = true;

  /// Mã đang hiện ở màn QR dự phòng.
  QrTicket? ticket;
  String get token => ticket?.token ?? '';

  final ValueNotifier<int> secondsLeft = ValueNotifier<int>(0);
  final ValueNotifier<int> surpriseLeft = ValueNotifier<int>(0);

  int get slotSeconds => ticket?.slotSeconds ?? 20;

  bool get isSurpriseActive => surpriseCheck?.isActive(DateTime.now()) ?? false;

  /// Chỉ mở điểm danh và gửi điểm danh bất ngờ được trong giờ học.
  bool get inClass => selected?.isOngoing(DateTime.now()) ?? false;

  @override
  Future<bool> fetch() async {
    final now = DateTime.now();
    final list = await _schedule.sessionsOn(now, user);
    final before = selected;
    var pick = list.where((s) => s.id == before?.id).firstOrNull;
    pick ??= list.where((s) => s.isOngoing(now)).firstOrNull;
    pick ??= list.where((s) => !s.hasEnded(now)).firstOrNull;
    pick ??= list.lastOrNull;

    var open = false;
    SessionCount count = (attended: 0, roster: 0);
    SurpriseCheck? latest;
    if (pick != null) {
      final (o, c, l) = await (
        _attendance.isOpen(pick.id),
        _attendance.counts([pick.id]),
        _surpriseChecks.latestForSession(pick.id),
      ).wait.onError<ParallelWaitError<dynamic, dynamic>>((e, _) => throw _firstError(e));
      open = o;
      count = c[pick.id] ?? count;
      latest = l;
    }
    // Trong lúc chờ, giảng viên có thể đã chọn buổi khác.
    if (selected?.id != before?.id) return false;

    _loadedDay = dateOnly(now);
    sessions = list;
    selected = pick;
    isOpen = open;
    if (!open) ticket = null;
    attended = count.attended;
    rosterSize = count.roster;
    surpriseCheck = latest;
    _watch(pick);
    _tick();
    return true;
  }

  static Object _firstError(ParallelWaitError<dynamic, dynamic> e) {
    final (a, b, c) = e.errors as (AsyncError?, AsyncError?, AsyncError?);
    return (a ?? b ?? c)!.error;
  }

  void select(ClassSession s) {
    if (s.id == selected?.id) return;
    selected = s;
    ticket = null;
    isOpen = false;
    attended = 0;
    surpriseCheck = null;
    _watch(s);
    notify();
    load();
  }

  /// Theo dõi trực tiếp số lượt điểm danh của buổi đang chọn (WebSocket ở bản API).
  void _watch(ClassSession? s) {
    if (s?.id == _liveSessionId) return;
    _liveSub?.cancel();
    _liveSub = null;
    _liveSessionId = s?.id;
    if (s == null) return;
    _liveSub = _attendance.watchSession(s.id).listen((records) {
      final now = records.where((r) => r.isAttended).length;
      if (disposed || now == attended) return;
      attended = now;
      notify();
    });
  }

  /// Mở hoặc đóng điểm danh. Trả câu báo lỗi nếu không làm được.
  Future<String?> toggleOpen() async {
    final s = selected;
    if (s == null || busy) return null;
    busy = true;
    notify();
    try {
      await _attendance.setOpen(s.id, !isOpen);
      await load();
      return null;
    } on RepositoryException catch (e) {
      return e.code == ErrorCodes.sessionEnded
          ? 'Buổi học đã kết thúc, không mở điểm danh được nữa.'
          : describeLoadError(e);
    } finally {
      busy = false;
      notify();
    }
  }

  /// Gửi điểm danh bất ngờ. Trả câu báo lỗi nếu không gửi được.
  Future<String?> triggerSurpriseCheck() async {
    final s = selected;
    if (s == null) return null;
    try {
      surpriseCheck = await _surpriseChecks.trigger(session: s, lecturer: user);
      _tick();
      notify();
      return null;
    } on RepositoryException catch (e) {
      return describeLoadError(e);
    }
  }

  /// Lấy mã mới khi mã đang hiện hết hạn.
  Future<void> _fetchQr() async {
    final s = selected;
    if (s == null || _fetchingQr) return;
    _fetchingQr = true;
    try {
      final t = await _attendance.currentQr(s.id);
      if (disposed || selected?.id != s.id) return;
      ticket = t;
      secondsLeft.value = t.secondsLeft(DateTime.now());
      loadError = null;
    } on RepositoryException catch (e) {
      if (disposed || selected?.id != s.id) return;
      ticket = null;
      if (e.code == ErrorCodes.sessionNotOpen) {
        isOpen = false;
      } else {
        loadError = describeLoadError(e);
      }
    } finally {
      _fetchingQr = false;
      notify();
    }
  }

  void _onForeground() {
    if (AppActivity.foreground.value) load();
  }

  void _tick() {
    if (disposed || !AppActivity.foreground.value) return;
    final now = DateTime.now();
    if (!sameDay(now, _loadedDay)) {
      // App mở qua đêm: danh sách buổi phải là của ngày mới.
      _loadedDay = dateOnly(now);
      selected = null;
      startOver();
      return;
    }
    final t = ticket;
    if (visible && isOpen && (t == null || !now.isBefore(t.expiresAt))) _fetchQr();
    secondsLeft.value = t?.secondsLeft(now) ?? 0;
    final wasRunning = surpriseLeft.value > 0;
    surpriseLeft.value = surpriseCheck?.secondsLeft(now) ?? 0;
    if (wasRunning != surpriseLeft.value > 0) notify();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _liveSub?.cancel();
    _merged.removeListener(load);
    AppActivity.foreground.removeListener(_onForeground);
    secondsLeft.dispose();
    surpriseLeft.dispose();
    super.dispose();
  }
}
