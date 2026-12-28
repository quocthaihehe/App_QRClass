import 'package:flutter/foundation.dart';

/// Lớp cha của mọi ViewModel.
///
/// ViewModel giữ dữ liệu của một màn hình. Khi dữ liệu đổi, gọi [notifyListeners]
/// để màn hình tự vẽ lại.
class BaseViewModel extends ChangeNotifier {
  bool _disposed = false; // màn hình đã đóng hay chưa

  /// Người dùng có thể đóng màn hình trong lúc app còn chờ máy chủ trả lời.
  /// Khi đó bỏ qua việc vẽ lại để không bị lỗi.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true; // đánh dấu màn hình đã đóng
    super.dispose();
  }
}
