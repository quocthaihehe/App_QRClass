import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'App.dart';
import 'Repository/AppRepositories.dart';
import 'Utils/Network/ServerSettings.dart';
import 'Utils/Network/TokenStore.dart';
import 'Utils/Parameter.dart';
import 'Utils/Theme/ThemeController.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Hai bộ nhớ không phụ thuộc nhau nên đọc cùng lúc
  var (prefs, tokens) = await (SharedPreferences.getInstance(), TokenStore.open()).wait;
  await startApp(prefs, tokens);
}

/// Chạy lại hàm này khi đổi địa chỉ máy chủ
Future<void> startApp(SharedPreferences prefs, TokenStore tokens) async {
  String? savedUrl = prefs.getString(ServerSettings.key);
  if (savedUrl != null) {
    Parameter.baseUrl = savedUrl;
  }
  runApp(QRClassApp(
    key: UniqueKey(),
    theme: ThemeController(prefs),
    repositories: AppRepositories.create(tokens),
    serverSettings: ServerSettings(prefs, onChanged: () => startApp(prefs, tokens)),
  ));
}
