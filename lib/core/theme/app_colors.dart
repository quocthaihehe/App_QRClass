import 'package:flutter/material.dart';

import 'app_palettes.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.line,
    required this.soft,
    required this.ink,
    required this.success,
    required this.danger,
    required this.warning,
  });

  factory AppColors.from(PaletteColors p, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final inkIsOnAccent = p.onAccent.computeLuminance() < 0.25;
    return AppColors(
      bg: p.bg,
      card: p.card,
      text: p.text,
      muted: p.muted,
      accent: p.accent,
      onAccent: p.onAccent,
      line: p.text.withValues(alpha: dark ? 0.08 : 0.06),
      soft: p.accent.withValues(alpha: dark ? 0.16 : 0.12),
      ink: inkIsOnAccent ? p.onAccent : p.text,
      success: dark ? const Color(0xFF3DD68C) : const Color(0xFF1E9E5A),
      danger: dark ? const Color(0xFFFF6B6B) : const Color(0xFFD93F3F),
      warning: dark ? const Color(0xFFF5B544) : const Color(0xFFC9820A),
    );
  }

  static const Color onInk = Color(0xFFFFFFFF);

  final Color bg;
  final Color card;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color line;
  final Color soft;
  final Color ink;
  final Color success;
  final Color danger;
  final Color warning;

  @override
  AppColors copyWith({
    Color? bg,
    Color? card,
    Color? text,
    Color? muted,
    Color? accent,
    Color? onAccent,
    Color? line,
    Color? soft,
    Color? ink,
    Color? success,
    Color? danger,
    Color? warning,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      card: card ?? this.card,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      line: line ?? this.line,
      soft: soft ?? this.soft,
      ink: ink ?? this.ink,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      line: Color.lerp(line, other.line, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// Màu cố định cho màn quét (luôn tối) và khung mã QR (luôn nền trắng để dễ quét).
class ScanColors {
  ScanColors._();

  static const Color bg = Color(0xFF0E1013);
  static const Color frame = Color(0xFF1A1D23);
  static const Color text = Color(0xFFF2F4F7);
  static const Color muted = Color(0xFF9AA1AD);
  static const Color qrPaper = Color(0xFFFFFFFF);
  static const Color qrInk = Color(0xFF14161A);
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
