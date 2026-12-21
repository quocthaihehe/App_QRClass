import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../../core/location/location_service.dart';
import '../../core/network/api_client.dart';
import '../../core/network/token_store.dart';
import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/geofence.dart';
import '../models/qr_token.dart';
import '../repositories/repositories.dart';
import 'realtime_client.dart';

String _day(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

List<Map<String, dynamic>> _list(dynamic data) =>
    (data as List).map((e) => (e as Map).cast<String, dynamic>()).toList();

Map<String, dynamic> _map(dynamic data) => (data as Map).cast<String, dynamic>();

/// Một ChangeNotifier công khai hàm báo thay đổi, dùng làm [changes] cho repository.
class _Changes extends ChangeNotifier {
  void ping() => notifyListeners();
}

// ---------------------------------------------------------------------------

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;
  final _changes = _Changes();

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
      final res = _map(await _api.post('/auth/login', {
        'email': email.trim(),
        'password': password,
        'deviceId': _tokens.deviceId,
      }));
      final user = _map(res['user']);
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

  /// Không xóa được dữ liệu trên server từ app; chỉ đăng xuất.
  @override
  Future<void> resetDemoData() => logout();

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
  Future<List<DeviceChangeRequest>> pendingDeviceChanges() async {
    try {
      return _list(await _api.get('/device-changes', query: {'status': 'pending'}))
          .map(DeviceChangeRequest.fromJson)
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
  final _changes = _Changes();
  final Map<String, (DateTime, List<ClassSession>)> _cache = {};

  static const _ttl = Duration(seconds: 30);

  @override
  Listenable get changes => _changes;

  Future<List<ClassSession>> _range(DateTime from, DateTime to) async {
    final key = '${_day(from)}_${_day(to)}';
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1) < _ttl) return hit.$2;
    try {
      final list = _list(await _api.get('/sessions', query: {'from': _day(from), 'to': _day(to)}))
          .map(ClassSession.fromJson)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      _cache[key] = (DateTime.now(), list);
      return list;
    } on ApiException catch (e) {
      debugPrint('Lấy lịch thất bại: ${e.code}');
      return hit?.$2 ?? const [];
    }
  }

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
    final list = await _range(today, addDays(today, days));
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
      return ClassSession.fromJson(_map(await _api.get('/sessions/$id')));
    } on ApiException catch (e) {
      if (e.code != ErrorCodes.sessionNotFound) debugPrint('Lấy buổi học thất bại: ${e.code}');
      return null;
    }
  }
}

// ---------------------------------------------------------------------------

class ApiAttendanceRepository implements AttendanceRepository {
  ApiAttendanceRepository(this._api, this._tokens, this._realtime) {
    _stateSub = _realtime.sessionState.listen((event) {
      _open[event.$1] = event.$2;
      _changes.ping();
    });
  }

  final ApiClient _api;
  final TokenStore _tokens;
  final RealtimeClient _realtime;
  final _changes = _Changes();
  final Map<String, bool> _open = {};
  StreamSubscription<(String, bool)>? _stateSub;

  @override
  Listenable get changes => _changes;

  bool get _isStudent => _tokens.userJson?['role'] == UserRole.student.name;

  AttendanceException _wrap(ApiException e) => AttendanceException(e.message, code: e.code);

  @override
  Future<List<AppUser>> roster() async {
    if (_isStudent) return const [];
    try {
      return _list(await _api.get('/roster')).map(AppUser.fromJson).toList();
    } on ApiException catch (e) {
      debugPrint('Lấy danh sách lớp thất bại: ${e.code}');
      return const [];
    }
  }

  /// Sinh viên không hỏi được trạng thái phiên; server kiểm tra lúc điểm danh.
  @override
  Future<bool> isOpen(String sessionId) async {
    if (_isStudent) return true;
    try {
      final open = _map(await _api.get('/sessions/$sessionId/state'))['isOpen'] == true;
      _open[sessionId] = open;
      return open;
    } on ApiException catch (_) {
      return _open[sessionId] ?? false;
    }
  }

  @override
  Future<void> setOpen(String sessionId, bool open, {LocationFix? anchor}) async {
    try {
      await _api.post(
        '/sessions/$sessionId/${open ? 'open' : 'close'}',
        open && anchor != null ? anchor.toJson() : null,
      );
      _open[sessionId] = open;
      _changes.ping();
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<Geofence?> geofence(String sessionId) async {
    try {
      return Geofence.tryParse(_map(await _api.get('/sessions/$sessionId/state'))['geofence']);
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<Geofence> updateGeofence(
    String sessionId, {
    LocationFix? anchor,
    bool useRoom = false,
    int? radiusM,
  }) async {
    try {
      final res = _map(await _api.put('/sessions/$sessionId/geofence', {
        ...?anchor?.toJson(),
        if (useRoom) 'useRoom': true,
        'radiusM': ?radiusM,
      }));
      _changes.ping();
      return Geofence.fromJson((res['geofence'] as Map).cast<String, dynamic>());
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<QrTicket> currentQr(String sessionId) async {
    try {
      return QrTicket.fromJson(_map(await _api.get('/sessions/$sessionId/qr')));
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

  /// Gửi lượt điểm danh kèm vị trí. Server trả khoảng cách tới tâm và vùng (trong/ngoài vòng).
  @override
  Future<AttendanceRecord> checkIn({
    required AppUser student,
    required ClassSession session,
    required String token,
    required LocationFix location,
  }) async {
    try {
      final rec = AttendanceRecord.fromJson(
        _map(await _api.post('/checkins', {'token': token, ...location.toJson()})),
      );
      _changes.ping();
      return rec;
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<List<AttendanceRecord>> forStudent(String studentId) async {
    try {
      return _list(await _api.get('/me/attendance')).map(AttendanceRecord.fromJson).toList();
    } on ApiException catch (e) {
      debugPrint('Lấy lịch sử thất bại: ${e.code}');
      return const [];
    }
  }

  @override
  Future<List<AttendanceRecord>> forSession(String sessionId) async {
    if (_isStudent) return const [];
    try {
      return _list(await _api.get('/sessions/$sessionId/attendance'))
          .map(AttendanceRecord.fromJson)
          .toList();
    } on ApiException catch (e) {
      debugPrint('Lấy danh sách điểm danh thất bại: ${e.code}');
      return const [];
    }
  }

  /// Bảng trực tiếp qua WebSocket. Mỗi lần có dữ liệu mới cũng báo [changes]
  /// để các màn hình đang đếm số người cập nhật theo.
  @override
  Stream<List<AttendanceRecord>> watchSession(String sessionId) {
    return _realtime.watch(sessionId).map((records) {
      scheduleMicrotask(_changes.ping);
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
      final rec = AttendanceRecord.fromJson(_map(await _api.put(
        '/sessions/${session.id}/attendance/${student.id}',
        {'status': status.name},
      )));
      _changes.ping();
      return rec;
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<AttendanceRecord> revoke({
    required ClassSession session,
    required String studentId,
    required AppUser editor,
  }) async {
    try {
      final rec = AttendanceRecord.fromJson(
        _map(await _api.post('/sessions/${session.id}/attendance/$studentId/revoke')),
      );
      _changes.ping();
      return rec;
    } on ApiException catch (e) {
      throw _wrap(e);
    }
  }

  /// Chỉ có ở bản Mock. Với server, lượt quét đến từ điện thoại sinh viên thật.
  @override
  Future<AppUser?> simulateRandomStudent(ClassSession session) async => null;

  void dispose() {
    _stateSub?.cancel();
  }
}
