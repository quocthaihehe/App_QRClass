import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/theme/theme_controller.dart';

/// Điểm bắt đầu của app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized(); // chuẩn bị Flutter trước khi dùng các thư viện
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]); // khóa màn hình dọc
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); // vẽ tràn ra cả thanh trạng thái
  final prefs = await SharedPreferences.getInstance(); // nơi lưu cài đặt giao diện trên máy
  runApp(QRClassApp(theme: ThemeController(prefs)));
}
