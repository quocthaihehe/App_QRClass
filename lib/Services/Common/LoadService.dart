import 'package:flutter/foundation.dart';

/// Lớp cha của các màn cập nhật liên tục. Màn con viết [fetch], ở đây lo gọi lại và báo vẽ lại
abstract class LoadService extends ChangeNotifier {
  bool loading = true;

  /// Đã từng tải được. Lần sau lỗi thì vẫn giữ dữ liệu cũ trên màn hình
  bool hasData = false;
  String loadError = '';

  bool disposed = false;
  Future<void>? _running;
  bool _again = false;

  /// Lấy dữ liệu, xong thì gọi [loadSuccess] hoặc [loadFail]
  Future<void> fetch();

  void loadSuccess() {
    loading = false;
    hasData = true;
    loadError = '';
  }

  void loadFail(String message) {
    loading = false;
    loadError = message;
  }

  /// Đang tải mà bị gọi thêm thì đợi xong rồi tải lại một lần, không gọi chồng nhau
  Future<void> load() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    _running = _loadUntilDone().whenComplete(() => _running = null);
    return _running!;
  }

  Future<void> _loadUntilDone() async {
    _again = true;
    while (_again && !disposed) {
      _again = false;
      await fetch();
      notify();
    }
  }

  void startOver() {
    loading = true;
    hasData = false;
    loadError = '';
    notify();
    load();
  }

  void notify() {
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
