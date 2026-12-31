import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'AppPalettes.dart';
import 'AppTheme.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    String? savedMode = _prefs.getString(_kMode);
    for (ThemeMode m in ThemeMode.values) {
      if (m.name == savedMode) _mode = m;
    }
  }

  static const String _kMode = 'qrclass.theme.mode';

  SharedPreferences _prefs;
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  late ThemeData light = buildAppTheme(AppPalettes.orange, Brightness.light);
  late ThemeData dark = buildAppTheme(AppPalettes.orange, Brightness.dark);

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _prefs.setString(_kMode, mode.name);
  }
}
