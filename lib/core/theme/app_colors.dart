import 'package:flutter/material.dart';

import 'app_palettes.dart';

/// Bộ màu đang dùng của app. Trong widget lấy ra bằng `context.colors`.
class AppColors extends ThemeExtension<AppColors> {
  /// Tạo bộ màu từ bảng màu [p], có chỉnh lại cho nền sáng hoặc tối.
  AppColors(PaletteColors p, Brightness brightness)
      : bg = p.bg,
        card = p.card,
        text = p.text,
        muted = p.muted,
        accent = p.accent,
        onAccent = p.onAccent,
        // withValues(alpha: ...) làm màu trong suốt, 0 là trong hẳn, 1 là đặc
        line = p.text.withValues(alpha: brightness == Brightness.dark ? 0.08 : 0.06),
        soft = p.accent.withValues(alpha: brightness == Brightness.dark ? 0.16 : 0.12),
        // Nút đậm trên thẻ màu nhấn: chọn màu nào tối hơn để chữ trắng dễ đọc
        ink = p.onAccent.computeLuminance() < 0.25 ? p.onAccent : p.text,
        success = brightness == Brightness.dark ? const Color(0xFF3DD68C) : const Color(0xFF1E9E5A),
        danger = brightness == Brightness.dark ? const Color(0xFFFF6B6B) : const Color(0xFFD93F3F),
        warning = brightness == Brightness.dark ? const Color(0xFFF5B544) : const Color(0xFFC9820A);

  static const Color onInk = Color(0xFFFFFFFF); // chữ trên nút đậm

  final Color bg; // nền màn hình
  final Color card; // nền thẻ
  final Color text; // chữ chính
  final Color muted; // chữ phụ
  final Color accent; // màu nhấn
  final Color onAccent; // chữ trên màu nhấn
  final Color line; // đường kẻ
  final Color soft; // màu nhấn rất nhạt, làm nền nút phụ
  final Color ink; // nền nút đậm
  final Color success; // thành công
  final Color danger; // lỗi, từ chối
  final Color warning; // cảnh báo

  /// Hai hàm dưới đây Flutter bắt buộc phải có khi thêm màu riêng vào theme.
  /// App không sửa từng màu lẻ nên trả về chính nó.
  @override
  AppColors copyWith() => this;

  /// Khi đổi giao diện sáng - tối: qua nửa thời gian chuyển thì dùng bộ màu mới.
  @override
  AppColors lerp(AppColors? other, double t) => other != null && t >= 0.5 ? other : this;
}

/// Màu cố định cho màn quét (luôn tối) và khung mã QR (luôn nền trắng để dễ quét).
class ScanColors {
  ScanColors._();

  static const Color bg = Color(0xFF0E1013); // nền màn hình
  static const Color frame = Color(0xFF1A1D23); // nền khung
  static const Color text = Color(0xFFF2F4F7); // chữ chính
  static const Color muted = Color(0xFF9AA1AD); // chữ phụ
  static const Color qrPaper = Color(0xFFFFFFFF); // nền mã QR
  static const Color qrInk = Color(0xFF14161A); // chữ trên nền mã QR
}

/// Cho phép viết ngắn gọn `context.colors`.
extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
