import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_palettes.dart';
import 'app_theme.dart';

/// Chế độ sáng, tối hoặc theo máy. Màu của app cố định là cam gốc.
class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    final savedMode = _prefs.getString(_kMode);
    for (final m in ThemeMode.values) {
      if (m.name == savedMode) _mode = m;
    }
  }

  static const _kMode = 'qrclass.theme.mode';

  final SharedPreferences _prefs;
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  // Chỉ dựng khi cần tới.
  late final ThemeData light = buildAppTheme(AppPalettes.orange, Brightness.light);
  late final ThemeData dark = buildAppTheme(AppPalettes.orange, Brightness.dark);

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _prefs.setString(_kMode, mode.name);
  }
}
