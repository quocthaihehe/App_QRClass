import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Trạng thái mạng dùng chung cho cả app, lấy từ Connectivity Plus.
///
/// Lưu ý: Connectivity Plus chỉ cho biết máy đang nối WiFi, 4G hay không nối gì.
/// Nối WiFi chưa chắc vào được Internet (ví dụ WiFi trường chưa đăng nhập),
/// trường hợp đó Dio sẽ báo lỗi kết nối khi gọi server.
class NetworkStatus extends ChangeNotifier {
  NetworkStatus({Connectivity? connectivity, bool startListening = true})
      : _connectivity = connectivity ?? Connectivity() {
    if (startListening) _start();
  }

  /// Bản cố định luôn có mạng, dùng cho chế độ Mock và test.
  NetworkStatus.alwaysOnline() : _connectivity = null {
    _checked = true;
  }

  final Connectivity? _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _online = true;
  bool _checked = false;

  bool get isOnline => _online;
  bool get isOffline => !_online;

  /// Đã đọc trạng thái ban đầu chưa. Trước đó coi như có mạng để không hiện banner nhầm.
  bool get checked => _checked;

  Future<void> _start() async {
    final c = _connectivity;
    if (c == null) return;
    _sub = c.onConnectivityChanged.listen(_apply);
    try {
      _apply(await c.checkConnectivity());
    } catch (_) {
      // Không đọc được trạng thái (máy ảo cũ...): giữ mặc định là có mạng.
    }
  }

  void _apply(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    _checked = true;
    if (online != _online) {
      _online = online;
      notifyListeners();
    }
  }

  /// Đọc lại ngay, dùng trước bước gửi điểm danh.
  Future<bool> refresh() async {
    final c = _connectivity;
    if (c == null) return _online;
    try {
      _apply(await c.checkConnectivity());
    } catch (_) {}
    return _online;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
