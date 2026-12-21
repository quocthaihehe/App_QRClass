import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lưu JWT, thông tin người dùng và mã thiết bị trong bộ nhớ an toàn của Android
/// (khóa nằm trong Android Keystore). Giá trị được nạp vào bộ nhớ lúc mở app
/// để các repository đọc đồng bộ.
class TokenStore {
  TokenStore._(this._storage);

  /// Bản chỉ nằm trong bộ nhớ, dùng cho test (không gọi plugin).
  @visibleForTesting
  factory TokenStore.inMemory({
    String deviceId = 'test-device',
    String? token,
    Map<String, dynamic>? userJson,
  }) {
    final store = TokenStore._(null)
      ..deviceId = deviceId
      ..token = token
      ..userJson = userJson;
    return store;
  }

  static const _kToken = 'qrclass.token';
  static const _kUser = 'qrclass.user';
  static const _kDevice = 'qrclass.device';

  final FlutterSecureStorage? _storage;

  String? token;
  Map<String, dynamic>? userJson;
  late String deviceId;

  static Future<TokenStore> open() async {
    final store = TokenStore._(const FlutterSecureStorage());
    await store._load();
    return store;
  }

  Future<void> _load() async {
    final storage = _storage!;
    token = await storage.read(key: _kToken);
    final rawUser = await storage.read(key: _kUser);
    if (rawUser != null) {
      try {
        userJson = jsonDecode(rawUser) as Map<String, dynamic>;
      } catch (_) {
        userJson = null;
      }
    }
    final existing = await storage.read(key: _kDevice);
    if (existing != null && existing.isNotEmpty) {
      deviceId = existing;
    } else {
      deviceId = _newDeviceId();
      await storage.write(key: _kDevice, value: deviceId);
    }
  }

  /// Mã ngẫu nhiên 128 bit, tạo một lần cho mỗi lần cài app.
  static String _newDeviceId() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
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
