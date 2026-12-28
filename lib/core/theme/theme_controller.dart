import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_palettes.dart';
import 'app_theme.dart';

/// Giữ lựa chọn giao diện (bảng màu, sáng hay tối) và lưu lại trên máy.
class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    // Đọc lựa chọn đã lưu. Chưa lưu lần nào thì giữ giá trị mặc định
    final savedPalette = _prefs.getString(_paletteKey);
    for (final id in PaletteId.values) {
      if (id.name == savedPalette) paletteId = id;
    }
    final savedMode = _prefs.getString(_modeKey);
    for (final value in ThemeMode.values) {
      if (value.name == savedMode) mode = value;
    }
  }

  // Tên của hai ô nhớ trên máy
  static const _paletteKey = 'qrclass.theme.palette';
  static const _modeKey = 'qrclass.theme.mode';

  final SharedPreferences _prefs;
  PaletteId paletteId = PaletteId.orange; // bảng màu đang chọn
  ThemeMode mode = ThemeMode.system; // theo máy, sáng hoặc tối

  PaletteSpec get _palette => AppPalettes.byId(paletteId);
  ThemeData get light => buildAppTheme(_palette, Brightness.light);
  ThemeData get dark => buildAppTheme(_palette, Brightness.dark);

  /// Đổi bảng màu.
  void setPalette(PaletteId id) {
    paletteId = id;
    _prefs.setString(_paletteKey, id.name); // lưu lại cho lần mở sau
    notifyListeners(); // cả app vẽ lại với màu mới
  }

  /// Đổi sáng, tối hoặc theo máy.
  void setMode(ThemeMode value) {
    mode = value;
    _prefs.setString(_modeKey, value.name);
    notifyListeners();
  }
}
