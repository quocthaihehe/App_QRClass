import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/theme/theme_controller.dart';
import 'data/app_repositories.dart';
import 'data/mock/mock_database.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  final db = MockDatabase.open(prefs);
  final theme = ThemeController(prefs);
  final config = AppConfig.fromEnvironment();
  final repos = config.useMock
      ? AppRepositories.mock(db)
      : await AppRepositories.api(config, db);
  runApp(QRClassApp(db: db, theme: theme, repositories: repos));
}
