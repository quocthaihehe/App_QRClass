import 'package:flutter/foundation.dart';

import '../errors/app_error.dart';

/// ViewModel có dữ liệu tải từ repository.
///
/// Phân biệt rõ "không có dữ liệu" với "chưa tải được": tải lỗi thì giữ dữ liệu cũ và ghi [loadError],
/// không bao giờ hiện danh sách trống như thể là thật. Nhiều lệnh tải dồn dập được gộp lại:
/// đang tải mà có thêm yêu cầu thì tải lại đúng một lần nữa.
abstract class LoadViewModel extends ChangeNotifier {
  bool loading = true;

  /// Đã tải thành công ít nhất một lần cho nội dung đang xem.
  bool hasData = false;

  /// Lần tải gần nhất bị lỗi gì, null nếu thành công.
  String? loadError;

  bool _disposed = false;
  Future<void>? _running;
  bool _again = false;

  bool get disposed => _disposed;

  /// Lấy dữ liệu rồi gán vào ViewModel. Trả false nếu kết quả đã lỗi thời
  /// (ví dụ người dùng vừa chuyển sang tuần khác), khi đó nó bị bỏ qua.
  @protected
  Future<bool> fetch();

  Future<void> load() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _loop();
  }

  Future<void> _loop() async {
    try {
      do {
        _again = false;
        await _once();
      } while (_again && !_disposed);
    } finally {
      _running = null;
    }
  }

  Future<void> _once() async {
    try {
      if (!await fetch()) return;
      loadError = null;
      hasData = true;
    } on RepositoryException catch (e) {
      loadError = describeLoadError(e);
    }
    loading = false;
    notify();
  }

  /// Chuyển sang nội dung khác: bỏ dữ liệu cũ để không hiện nhầm dưới tiêu đề mới.
  @protected
  void startOver() {
    loading = true;
    hasData = false;
    loadError = null;
    notify();
    load();
  }

  @protected
  void notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
