import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../../core/network/api_client.dart';
import '../../core/network/token_store.dart';
import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/qr_token.dart';
import '../repositories/repositories.dart';
import 'api_support.dart';
import 'realtime_client.dart';

// ---------------------------------------------------------------------------

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;
  final _changes = Changes();

  @override
  Listenable get changes => _changes;

  @override
  AppUser? get currentUser {
    final j = _tokens.userJson;
    if (j == null || _tokens.token == null) return null;
    try {
      return AppUser.fromJson(j);
    } catch (_) {
      return null;
    }
  }

  AuthException _wrap(ApiException e) => AuthException(e.message, code: e.code);

  @override
  Future<AppUser> login(String email, String password) async {
    try {
      final res = mapOf(await _api.post('/auth/login', {
        'email': email.trim(),
        'password': password,
        'deviceId': _tokens.deviceId,
      }));
      final user = mapOf(res['user']);
      await _tokens.saveSession(res['accessToken'] as String, user);
      _changes.ping();
      return AppUser.fromJson(user);
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> logout() async {
    await _tokens.clearSession();
    _changes.ping();
  }

  /// Token hết hạn hoặc bị thu hồi: xóa phiên, router tự đưa về màn đăng nhập.
  Future<void> expireSession() => logout();

  @override
  Future<void> requestDeviceChange(String email, String password) async {
    try {
      await _api.post('/auth/device-change', {
        'email': email.trim(),
        'password': password,
        'deviceId': _tokens.deviceId,
      });
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<List<ChangeRequest>> pendingDeviceChanges() async {
    try {
      return listOf(await _api.get('/device-changes', query: {'status': 'pending'}))
          .map((j) => ChangeRequest.fromJson(ChangeKind.device, j))
          .toList();
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> reviewDeviceChange(String id, {required bool approve}) async {
    try {
      await _api.post('/device-changes/$id/${approve ? 'approve' : 'reject'}');
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }
}

// ---------------------------------------------------------------------------

/// Lịch học lấy từ server. Kết quả được giữ 30 giây vì nhiều màn hình đọc lại liên tục.
class ApiScheduleRepository implements ScheduleRepository {
  ApiScheduleRepository(this._api);

  final ApiClient _api;
  final _changes = Changes();
  final Map<String, (DateTime, List<ClassSession>)> _cache = {};

  /// Tăng khi đổi tài khoản, để câu trả lời đến muộn của người trước không lọt vào bộ nhớ.
  int _session = 0;

  static const _ttl = Duration(seconds: 30);

  @override
  Listenable get changes => _changes;

  Future<List<ClassSession>> _range(DateTime from, DateTime to) async {
    final key = '${dayParam(from)}_${dayParam(to)}';
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1) < _ttl) return hit.$2;
    final session = _session;
    try {
      final list = listOf(await _api.get('/sessions', query: {'from': dayParam(from), 'to': dayParam(to)}))
          .map(ClassSession.fromJson)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      if (session == _session) _cache[key] = (DateTime.now(), list);
      return list;
    } on ApiException catch (e) {
      // Lịch ít đổi, nên mất mạng thì dùng bản đã tải. Chưa có bản nào thì báo lỗi,
      // không trả danh sách trống kẻo người dùng tưởng là không có lớp.
      if (hit != null && _isNetworkError(e.code)) return hit.$2;
      throw AttendanceException(e.message, code: e.code);
    }
  }

  static bool _isNetworkError(String code) =>
      code == ErrorCodes.networkOffline || code == ErrorCodes.networkTimeout;

  /// Bỏ bản đã tải để lần sau hỏi lại server, và báo các màn hình tải lại.
  void refresh() {
    for (final e in _cache.entries.toList()) {
      _cache[e.key] = (DateTime.fromMillisecondsSinceEpoch(0), e.value.$2);
    }
    _changes.ping();
  }

  /// Đổi tài khoản: lịch của người trước không được hiện cho người sau.
  void clear() {
    _session++;
    _cache.clear();
  }

  @override
  Future<List<ClassSession>> sessionsBetween(DateTime from, DateTime to, AppUser user) =>
      _range(dateOnly(from), dateOnly(to));

  @override
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user) {
    final d = dateOnly(day);
    return _range(d, d);
  }

  @override
  Future<ClassSession?> ongoing(AppUser user, DateTime now) async {
    for (final s in await sessionsOn(now, user)) {
      if (s.isOngoing(now)) return s;
    }
    return null;
  }

  @override
  Future<List<ClassSession>> upcoming(AppUser user, DateTime now, {int days = 7}) async {
    final today = dateOnly(now);
    final list = await sessionsBetween(today, addDays(today, days), user);
    return list.where((s) => !s.hasEnded(now)).toList();
  }

  @override
  Future<ClassSession?> byId(String id) async {
    for (final entry in _cache.values) {
      for (final s in entry.$2) {
        if (s.id == id) return s;
      }
    }
    try {
      return ClassSession.fromJson(mapOf(await _api.get('/sessions/$id')));
    } on ApiException catch (e) {
      if (e.code == ErrorCodes.sessionNotFound) return null;
      throw AttendanceException(e.message, code: e.code);
    }
  }
}

// ---------------------------------------------------------------------------

class ApiAttendanceRepository implements AttendanceRepository {
  ApiAttendanceRepository(this._api, this._realtime) {
    _stateSub = _realtime.sessionState.listen((event) {
      _open[event.$1] = event.$2;
      _changes.ping();
    });
  }

  final ApiClient _api;
  final RealtimeClient _realtime;
  final _changes = Changes();
  final Map<String, bool> _open = {};
  StreamSubscription<(String, bool)>? _stateSub;

  @override
  Listenable get changes => _changes;

  @override
  ValueListenable<bool> get liveConnected => _realtime.online;

  AttendanceException _wrap(ApiException e) => AttendanceException(e.message, code: e.code);

  void refresh() => _changes.ping();

  /// Đổi tài khoản: bỏ trạng thái đã nhớ.
  void clear() => _open.clear();

  @override
  Future<List<AppUser>> roster(String sessionId) => guard(
        () async => listOf(await _api.get('/sessions/$sessionId/roster')).map(AppUser.fromJson).toList(),
      );

  @override
  Future<Map<String, SessionCount>> counts(List<String> sessionIds) async {
    if (sessionIds.isEmpty) return const {};
    return guard(() async {
      final data = await _api.get('/attendance/counts', query: {'ids': sessionIds.join(',')});
      return {
        for (final j in listOf(data))
          j['sessionId'] as String: (
            attended: (j['attended'] as num).toInt(),
            roster: (j['roster'] as num).toInt(),
          ),
      };
    });
  }

  @override
  Future<bool> isOpen(String sessionId) async {
    try {
      final open = mapOf(await _api.get('/sessions/$sessionId/state'))['isOpen'] == true;
      _open[sessionId] = open;
      return open;
    } on ApiException catch (e) {
      final known = _open[sessionId];
      if (known != null) return known;
      throw _wrap(e);
    }
  }

  @override
  Future<void> setOpen(String sessionId, bool open) async {
    try {
      await _api.post('/sessions/$sessionId/${open ? 'open' : 'close'}');
      _open[sessionId] = open;
      _changes.ping();
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<QrTicket> currentQr(String sessionId) async {
    try {
      return QrTicket.fromJson(mapOf(await _api.get('/sessions/$sessionId/qr')));
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> pairDisplay(String sessionId, String code) async {
    try {
      await _api.post('/sessions/$sessionId/displays', {'code': code});
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<CheckInPass> scan({required AppUser student, required String token}) async {
    try {
      final j = mapOf(await _api.post('/checkins/scan', {'token': token}));
      return CheckInPass(
        ticket: j['ticket'] as String,
        session: ClassSession.fromJson(mapOf(j['session'])),
        // Tính bằng đồng hồ của máy này, giờ điện thoại có lệch giờ server cũng không sao.
        expiresAt: DateTime.now().add(Duration(seconds: (j['seconds'] as num).toInt())),
      );
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required CheckInPass pass,
    required List<double> face,
  }) async {
    try {
      final rec = AttendanceRecord.fromJson(
        mapOf(await _api.post('/checkins', {'ticket': pass.ticket, 'face': face})),
      );
      _changes.ping();
      return rec;
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<List<AttendanceRecord>> forStudent(String studentId) => guard(
        () async => listOf(await _api.get('/me/attendance')).map(AttendanceRecord.fromJson).toList(),
      );

  @override
  Future<List<AttendanceRecord>> forSession(String sessionId) => guard(
        () async => listOf(await _api.get('/sessions/$sessionId/attendance'))
            .map(AttendanceRecord.fromJson)
            .toList(),
      );

  /// Bảng trực tiếp qua WebSocket. Có dữ liệu mới thì cũng báo [changes] để các màn đang đếm
  /// số người cập nhật theo, nhưng tối đa 2 giây một lần: cả lớp quét cùng lúc thì không
  /// phải mỗi lượt quét lại kéo theo vài request.
  @override
  Stream<List<AttendanceRecord>> watchSession(String sessionId) {
    return _realtime.watch(sessionId).map((records) {
      // Đợi hết lượt phát hiện tại rồi mới báo, để màn đang nghe nhận bảng trước.
      scheduleMicrotask(() => _changes.pingThrottled(const Duration(seconds: 2)));
      return records;
    });
  }

  @override
  Future<AttendanceRecord> markManual({
    required ClassSession session,
    required AppUser student,
    required AttendanceStatus status,
    required AppUser editor,
  }) async {
    try {
      final rec = AttendanceRecord.fromJson(mapOf(await _api.put(
        '/sessions/${session.id}/attendance/${student.id}',
        {'status': status.name},
      )));
      _changes.ping();
      return rec;
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  void dispose() {
    _stateSub?.cancel();
    _changes.dispose();
  }
}

// ---------------------------------------------------------------------------

/// Khuôn mặt lưu và so khớp trên server. App chỉ gửi vector, không gửi ảnh.
class ApiFaceRepository implements FaceRepository {
  ApiFaceRepository(this._api);

  final ApiClient _api;
  final _changes = Changes();

  @override
  Listenable get changes => _changes;

  void refresh() => _changes.ping();

  FaceStatus _status(dynamic data) {
    final j = mapOf(data);
    return FaceStatus(
      registered: j['registered'] == true,
      changePending: j['changePending'] == true,
    );
  }

  @override
  Future<FaceStatus> status(String userId) => guard(() async => _status(await _api.get('/me/face')));

  @override
  Future<FaceStatus> register(String userId, List<double> face) => guard(() async {
        final status = _status(await _api.post('/me/face', {'face': face}));
        _changes.ping();
        return status;
      });

  @override
  Future<bool> verify(String userId, List<double> face) => guard(
        () async => mapOf(await _api.post('/me/face/verify', {'face': face}))['matched'] == true,
      );

  @override
  Future<List<ChangeRequest>> pendingChanges() => guard(
        () async => listOf(await _api.get('/face-changes'))
            .map((j) => ChangeRequest.fromJson(ChangeKind.face, j))
            .toList(),
      );

  @override
  Future<void> reviewChange(String id, {required bool approve}) =>
      guard(() async {
        await _api.post('/face-changes/$id/${approve ? 'approve' : 'reject'}');
        _changes.ping();
      });
}
