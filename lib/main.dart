import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'App.dart';
import 'Repository/AppRepositories.dart';
import 'Utils/Network/ServerFinder.dart';
import 'Utils/Network/ServerSettings.dart';
import 'Utils/Network/TokenStore.dart';
import 'Utils/Parameter.dart';
import 'Utils/Theme/ThemeController.dart';
import 'Views/Auth/ServerSearchView.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Hai bộ nhớ không phụ thuộc nhau nên đọc cùng lúc
  var (prefs, tokens) = await (SharedPreferences.getInstance(), TokenStore.open()).wait;

  // late vì onChanged bên dưới cần dùng lại chính biến này
  late ServerSettings serverSettings;
  serverSettings = ServerSettings(
    prefs,
    finder: ServerFinder(),
    onChanged: () => startApp(prefs, tokens, serverSettings),
  );

  // Bình thường: hiện màn dò server, tìm thấy thì màn đó gọi startApp
  if (ServerSettings.canSearch) {
    runApp(ServerSearchApp(theme: ThemeController(prefs), serverSettings: serverSettings));
    return;
  }

  // Bản đóng gói có sẵn địa chỉ thì vào thẳng app
  String? savedUrl = prefs.getString(ServerSettings.key);
  if (savedUrl != null) {
    Parameter.baseUrl = savedUrl;
  }
  await startApp(prefs, tokens, serverSettings);
}

/// Chạy lại hàm này khi đổi địa chỉ máy chủ
Future<void> startApp(
  SharedPreferences prefs,
  TokenStore tokens,
  ServerSettings serverSettings,
) async {
  AppRepositories repositories = AppRepositories.create(tokens);
  // Gọi API không tới được server thì tự dò lại địa chỉ
  if (ServerSettings.canSearch) {
    repositories.apiClient?.onServerLost = serverSettings.serverLost;
  }
  runApp(QRClassApp(
    key: UniqueKey(),
    theme: ThemeController(prefs),
    repositories: repositories,
    serverSettings: serverSettings,
  ));
}
