import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_palettes.dart';
import 'app_typography.dart';

/// Tạo giao diện chung (màu nền, ô nhập, thông báo...) từ một bảng màu.
ThemeData buildAppTheme(PaletteSpec spec, Brightness brightness) {
  final p = spec.of(brightness); // bản sáng hoặc bản tối
  final colors = AppColors(p, brightness);
  // Màu cho các widget có sẵn của Flutter
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.accent,
    onSecondary: p.onAccent,
    error: colors.danger,
    onError: Colors.white,
    surface: p.card,
    onSurface: p.text,
  );
  final base = ThemeData(brightness: brightness, useMaterial3: true, colorScheme: scheme);

  // Viền bo tròn của ô nhập chữ
  OutlineInputBorder border(BorderSide side) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: side);
  final accentBorder = border(BorderSide(color: p.accent, width: 1.5)); // đang nhập
  final errorBorder = border(BorderSide(color: colors.danger, width: 1.5)); // nhập sai

  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    // Tắt hiệu ứng loang màu khi chạm, vì app dùng hiệu ứng thu nhỏ của Pressable
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    dividerColor: colors.line,
    extensions: [colors], // bộ màu riêng của app
    // Mở màn hình mới bằng cách trượt ngang
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    // Bảng trượt lên từ dưới
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      modalBackgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: colors.muted.withValues(alpha: 0.4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    // Thông báo nhanh ở cuối màn hình
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: AppText.body(14, p.bg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    // Ô nhập chữ
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: AppText.body(15, p.muted),
      border: border(BorderSide.none),
      enabledBorder: border(BorderSide.none),
      focusedBorder: accentBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: errorBorder,
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.accent),
  );
}
