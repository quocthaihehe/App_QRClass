import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/server_settings.dart';
import 'core/network/token_store.dart';
import 'core/theme/theme_controller.dart';
import 'data/app_repositories.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Không chờ các lệnh gọi hệ thống mà khung hình đầu không cần tới.
  unawaited(SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]));
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Đọc cài đặt và phiên đăng nhập cùng lúc.
  final tokensLoading = TokenStore.open()..ignore();
  final prefs = await SharedPreferences.getInstance();
  await _start(prefs, tokensLoading);
}

/// Dựng app. Gọi lại khi người dùng đổi địa chỉ máy chủ.
Future<void> _start(SharedPreferences prefs, Future<TokenStore> tokensLoading) async {
  final saved = ServerSettings.saved(prefs);
  final config = saved == null ? AppConfig.fromEnvironment() : AppConfig(apiBaseUrl: saved);
  final tokens = await tokensLoading;
  runApp(QRClassApp(
    // Khóa mới để toàn bộ kết nối cũ được đóng và dựng lại.
    key: UniqueKey(),
    theme: ThemeController(prefs),
    repositories: AppRepositories.api(config, tokens),
    server: ServerSettings(prefs, onChanged: () => _start(prefs, tokensLoading)),
  ));
}
