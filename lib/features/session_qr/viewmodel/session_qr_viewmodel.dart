import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/location/location_service.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/geofence.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';

/// Màn QR của giảng viên: mở/đóng điểm danh, ghép trang chiếu trên laptop,
/// hiện mã dự phòng trên điện thoại và gửi điểm danh bất ngờ.
///
/// Mã QR lấy từ repository (bản API do server ký), app không tự ký mã.
class SessionQrViewModel extends ChangeNotifier {
  SessionQrViewModel({
    required this.user,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    SurpriseCheckRepository? surpriseChecks,
    LocationService? location,
  })  : _schedule = schedule,
        _attendance = attendance,
        _surpriseChecks = surpriseChecks,
        _location = location {
    _attendance.changes.addListener(_refreshCounts);
    _surpriseChecks?.changes.addListener(_refreshSurprise);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final SurpriseCheckRepository? _surpriseChecks;
  final LocationService? _location;
  Timer? _timer;
  StreamSubscription<List<AttendanceRecord>>? _liveSub;
  String? _liveSessionId;
  bool _disposed = false;
  bool _fetchingQr = false;

  List<ClassSession> sessions = const [];
  ClassSession? selected;
  bool isOpen = false;
  int attended = 0;
  int rosterSize = 0;
  SurpriseCheck? surpriseCheck;
  bool loading = true;
  bool busy = false;

  /// Mã đang hiện ở màn QR dự phòng.
  QrTicket? ticket;
  String token = '';
  int secondsLeft = 0;
  int surpriseSecondsLeft = 0;

  int get slotSeconds => ticket?.slotSeconds ?? QrTokenService.slotSeconds;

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
    _watch(pick);
    await Future.wait([_refreshCounts(), _refreshSurprise()]);
    loading = false;
    _tick();
  }

  Future<void> select(ClassSession s) async {
    selected = s;
    ticket = null;
    token = '';
    _watch(s);
    notifyListeners();
    await Future.wait([_refreshCounts(), _refreshSurprise()]);
    _tick();
  }

  /// Theo dõi trực tiếp số lượt điểm danh của buổi đang chọn (WebSocket ở bản API).
  void _watch(ClassSession? s) {
    if (s?.id == _liveSessionId) return;
    _liveSub?.cancel();
    _liveSub = null;
    _liveSessionId = s?.id;
    if (s == null) return;
    _liveSub = _attendance.watchSession(s.id).listen((records) {
      if (_disposed) return;
      attended = records.where((r) => r.isAttended).length;
      notifyListeners();
    });
  }

  /// Câu báo sau khi mở: tâm điểm danh lấy từ đâu.
  String? notice;

  /// Vị trí giảng viên lúc mở, dùng làm tâm. Không lấy được thì trả null để
  /// server dùng tọa độ phòng học; việc mở điểm danh không bị chặn vì GPS.
  Future<LocationFix?> _lecturerFix() async {
    final loc = _location;
    if (loc == null) return null;
    try {
      return await loc.current(timeout: const Duration(seconds: 8));
    } on LocationException {
      return null;
    }
  }

  static String _fenceNotice(Geofence? f) {
    if (f == null) return 'Đã mở điểm danh.';
    if (f.source == AnchorSource.lecturer) {
      final acc = f.accuracyM == null ? '' : ', sai số ${f.accuracyM!.round()} m';
      return 'Tâm điểm danh là vị trí của bạn$acc. Bán kính ${f.radiusM} m.';
    }
    return 'Không lấy được vị trí đủ chính xác, tâm là tọa độ phòng học. Có thể dời tâm trong Bản đồ.';
  }

  /// Mở hoặc đóng điểm danh. Trả câu báo lỗi nếu không làm được; mở thành công thì
  /// đặt [notice] cho biết tâm đang dùng.
  Future<String?> toggleOpen() async {
    final s = selected;
    if (s == null || busy) return null;
    busy = true;
    notice = null;
    notifyListeners();
    try {
      final opening = !isOpen;
      final anchor = opening ? await _lecturerFix() : null;
      await _attendance.setOpen(s.id, opening, anchor: anchor);
      isOpen = opening;
      ticket = null;
      token = '';
      if (opening) {
        try {
          notice = _fenceNotice(await _attendance.geofence(s.id));
        } on AttendanceException {
          notice = null;
        }
      }
      return null;
    } on AttendanceException catch (e) {
      return describeError(e.code, fallbackMessage: e.message).message;
    } finally {
      busy = false;
      if (!_disposed) {
        await _refreshCounts();
        _tick();
      }
    }
  }

  /// Ghép trang chiếu đang mở trên laptop. Trả câu báo lỗi nếu mã sai.
  Future<String?> pairDisplay(String code) async {
    final s = selected;
    if (s == null) return 'Chưa chọn buổi học.';
    final clean = QrFormat.pairingCodeOf(code);
    if (clean == null) return 'Mã ghép gồm 6 chữ số, hiện trên màn chiếu.';
    try {
      await _attendance.pairDisplay(s.id, clean);
      return null;
    } on AttendanceException catch (e) {
      final info = describeError(e.code, fallbackMessage: e.message);
      return e.code == ErrorCodes.pairingInvalid ? e.message : info.message;
    }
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
    if (!open) {
      ticket = null;
      token = '';
    }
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

  /// Lấy mã mới khi mã đang hiện sắp hết hạn.
  Future<void> _fetchQr() async {
    final s = selected;
    if (s == null || _fetchingQr) return;
    _fetchingQr = true;
    try {
      final t = await _attendance.currentQr(s.id);
      if (_disposed || selected?.id != s.id) return;
      ticket = t;
      token = t.token;
    } on AttendanceException catch (e) {
      if (e.code == ErrorCodes.sessionNotOpen) isOpen = false;
      ticket = null;
      token = '';
    } finally {
      _fetchingQr = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _tick() {
    if (_disposed) return;
    final now = DateTime.now();
    final t = ticket;
    if (isOpen && selected != null && (t == null || !now.isBefore(t.expiresAt))) {
      _fetchQr();
    }
    secondsLeft = t?.secondsLeft(now) ?? 0;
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
    _liveSub?.cancel();
    _attendance.changes.removeListener(_refreshCounts);
    _surpriseChecks?.changes.removeListener(_refreshSurprise);
    super.dispose();
  }
}
