import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_palettes.dart';
import 'app_theme.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    final savedPalette = _prefs.getString(_kPalette);
    for (final id in PaletteId.values) {
      if (id.name == savedPalette) _palette = id;
    }
    final savedMode = _prefs.getString(_kMode);
    for (final m in ThemeMode.values) {
      if (m.name == savedMode) _mode = m;
    }
    _rebuild();
  }

  static const _kPalette = 'qrclass.theme.palette';
  static const _kMode = 'qrclass.theme.mode';

  final SharedPreferences _prefs;
  PaletteId _palette = PaletteId.orange;
  ThemeMode _mode = ThemeMode.system;
  late ThemeData _light;
  late ThemeData _dark;

  PaletteId get paletteId => _palette;
  PaletteSpec get spec => AppPalettes.byId(_palette);
  ThemeMode get mode => _mode;
  ThemeData get light => _light;
  ThemeData get dark => _dark;

  void _rebuild() {
    _light = buildAppTheme(spec, Brightness.light);
    _dark = buildAppTheme(spec, Brightness.dark);
  }

  Future<void> setPalette(PaletteId id) async {
    if (id == _palette) return;
    _palette = id;
    _rebuild();
    notifyListeners();
    await _prefs.setString(_kPalette, id.name);
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _prefs.setString(_kMode, mode.name);
  }
}
