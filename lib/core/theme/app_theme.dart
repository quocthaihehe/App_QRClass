import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_palettes.dart';
import 'app_typography.dart';

ThemeData buildAppTheme(PaletteSpec spec, Brightness brightness) {
  final p = spec.of(brightness);
  final colors = AppColors.from(p, brightness);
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

  OutlineInputBorder border(Color color, [double width = 0]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: width == 0 ? BorderSide.none : BorderSide(color: color, width: width),
      );

  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    dividerColor: colors.line,
    extensions: <ThemeExtension<dynamic>>[colors],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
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
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: AppText.body(14, p.bg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: AppText.body(15, p.muted),
      border: border(colors.line),
      enabledBorder: border(colors.line),
      focusedBorder: border(p.accent, 1.5),
      errorBorder: border(colors.danger, 1.5),
      focusedErrorBorder: border(colors.danger, 1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.accent),
  );
}
