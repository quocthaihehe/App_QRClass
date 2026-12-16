import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import '../repositories/repositories.dart';

class ApiClient extends ChangeNotifier {
  ApiClient(this._prefs, {http.Client? client}) : _client = client ?? http.Client() {
    _loadStoredSession();
  }

  static const _kAuthToken = 'qrclass.api.authToken';
  static const _kDeviceToken = 'qrclass.api.deviceToken';
  static const _kDeviceId = 'qrclass.api.deviceId';
  static const _kDeviceFp = 'qrclass.api.deviceFingerprint';
  static const _kUserJson = 'qrclass.api.currentUser';
  static const _kBaseUrl = 'qrclass.api.baseUrl';

  final SharedPreferences _prefs;
  final http.Client _client;

  String? _authToken;
  String? _deviceToken;
  String? _deviceId;
  AppUser? _currentUser;
  int _serverOffsetMs = 0;

  AppUser? get currentUser => _currentUser;
  String? get authToken => _authToken;
  String? get deviceId => _deviceId;
  DateTime get serverNow => DateTime.now().add(Duration(milliseconds: _serverOffsetMs));

  String get baseUrl {
    final override = _prefs.getString(_kBaseUrl);
    if (override != null && override.isNotEmpty) return override;
    const envUrl = String.fromEnvironment('QRCLASS_API_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:8080';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  Future<void> setBaseUrl(String url) async {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) {
      await _prefs.remove(_kBaseUrl);
    } else {
      await _prefs.setString(_kBaseUrl, trimmed);
    }
    notifyListeners();
  }

  String getOrCreateDeviceFingerprint() {
    var fp = _prefs.getString(_kDeviceFp);
    if (fp == null || fp.isEmpty) {
      final rnd = Random.secure();
      final bytes = List.generate(12, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'));
      fp = 'qrc-${defaultTargetPlatform.name}-${bytes.join()}';
      _prefs.setString(_kDeviceFp, fp);
    }
    return fp;
  }

  void _loadStoredSession() {
    _authToken = _prefs.getString(_kAuthToken);
    _deviceToken = _prefs.getString(_kDeviceToken);
    _deviceId = _prefs.getString(_kDeviceId);
    final userRaw = _prefs.getString(_kUserJson);
    if (userRaw != null) {
      try {
        _currentUser = AppUser.fromJson(jsonDecode(userRaw) as Map<String, dynamic>);
      } catch (_) {
        _currentUser = null;
      }
    }
  }

  Future<void> saveSession({
    required AppUser user,
    required String token,
    required String deviceId,
    required String deviceToken,
  }) async {
    _currentUser = user;
    _authToken = token;
    _deviceId = deviceId;
    _deviceToken = deviceToken;
    await _prefs.setString(_kUserJson, jsonEncode(user.toJson()));
    await _prefs.setString(_kAuthToken, token);
    await _prefs.setString(_kDeviceId, deviceId);
    await _prefs.setString(_kDeviceToken, deviceToken);
    notifyListeners();
  }

  Future<void> clearSession() async {
    _currentUser = null;
    _authToken = null;
    _deviceId = null;
    _deviceToken = null;
    await _prefs.remove(_kUserJson);
    await _prefs.remove(_kAuthToken);
    await _prefs.remove(_kDeviceId);
    await _prefs.remove(_kDeviceToken);
    notifyListeners();
  }

  void markChanged() => notifyListeners();

  Map<String, String> _headers({bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        if (_authToken != null) 'Authorization': 'Bearer $_authToken',
        if (_deviceToken != null) 'X-Device-Token': _deviceToken!,
        if (_deviceId != null) 'X-Device-Id': _deviceId!,
      };

  void _syncTime(Map<String, dynamic> data) {
    final epoch = data['serverEpochMs'];
    if (epoch is num) {
      _serverOffsetMs = epoch.toInt() - DateTime.now().millisecondsSinceEpoch;
    }
  }

  Future<Map<String, dynamic>> get(String path) async {
    return _request(() => _client.get(Uri.parse('$baseUrl$path'), headers: _headers()));
  }

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) async {
    return _request(
      () => _client.post(
        Uri.parse('$baseUrl$path'),
        headers: _headers(),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<Map<String, dynamic>> delete(String path) async {
    return _request(() => _client.delete(Uri.parse('$baseUrl$path'), headers: _headers()));
  }

  Future<Map<String, dynamic>> _request(Future<http.Response> Function() call) async {
    http.Response res;
    try {
      res = await call().timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const AttendanceException(
        'Kết nối tới máy chủ quá thời gian. Vui lòng thử lại.',
        code: 'NETWORK_ERROR',
      );
    } catch (_) {
      throw const AttendanceException(
        'Không thể kết nối đến máy chủ. Vui lòng kiểm tra kết nối mạng.',
        code: 'NETWORK_ERROR',
      );
    }

    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw const AttendanceException(
        'Phản hồi từ máy chủ không hợp lệ.',
        code: 'INTERNAL_ERROR',
      );
    }

    _syncTime(data);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data;
    }

    final code = (data['code'] as String?) ?? 'INTERNAL_ERROR';
    final message = (data['message'] as String?) ?? 'Đã có lỗi xảy ra.';
    if (res.statusCode == 401 && code == 'UNAUTHORIZED') {
      await clearSession();
    }
    throw AttendanceException(message, code: code);
  }
}
