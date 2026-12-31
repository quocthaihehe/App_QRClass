import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lưu token, người dùng và mã thiết bị vào bộ nhớ an toàn của Android
class TokenStore {
  TokenStore._(this._storage);

  @visibleForTesting
  factory TokenStore.inMemory({
    String deviceId = 'test-device',
    String? token,
    Map<String, dynamic>? userJson,
  }) {
    TokenStore store = TokenStore._(null)
      ..deviceId = deviceId
      ..token = token
      ..userJson = userJson;
    return store;
  }

  static const String _kToken = 'qrclass.token';
  static const String _kUser = 'qrclass.user';
  static const String _kDevice = 'qrclass.device';

  FlutterSecureStorage? _storage;

  String? token;
  Map<String, dynamic>? userJson;
  late String deviceId;

  static Future<TokenStore> open() async {
    TokenStore store = TokenStore._(FlutterSecureStorage());
    try {
      await store._load();
    } catch (e) {
      // Bộ nhớ bị hỏng thì xóa để app vẫn mở được
      debugPrint('Không đọc được bộ nhớ an toàn, tạo lại: $e');
      await store._storage!.deleteAll();
      await store._load();
    }
    return store;
  }

  Future<void> _load() async {
    FlutterSecureStorage storage = _storage!;
    Map<String, String> all = await storage.readAll();
    token = all[_kToken];
    String? rawUser = all[_kUser];
    if (rawUser != null) {
      try {
        userJson = jsonDecode(rawUser) as Map<String, dynamic>;
      } catch (_) {
        userJson = null;
      }
    }
    String? existing = all[_kDevice];
    if (existing != null && existing.isNotEmpty) {
      deviceId = existing;
    } else {
      deviceId = _newDeviceId();
      await storage.write(key: _kDevice, value: deviceId);
    }
  }

  static String _newDeviceId() {
    Random r = Random.secure();
    List<int> bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> saveSession(String newToken, Map<String, dynamic> user) async {
    token = newToken;
    userJson = user;
    await _storage?.write(key: _kToken, value: newToken);
    await _storage?.write(key: _kUser, value: jsonEncode(user));
  }

  Future<void> clearSession() async {
    token = null;
    userJson = null;
    await _storage?.delete(key: _kToken);
    await _storage?.delete(key: _kUser);
  }
}
