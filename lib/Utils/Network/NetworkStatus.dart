import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Theo dõi máy có đang nối mạng không, dùng thư viện Connectivity Plus
class NetworkStatus extends ChangeNotifier {
  bool isOnline = true;
  Connectivity? _connectivity;
  StreamSubscription? _subscription;

  // 1. Mở app: lắng nghe, mỗi lần bật hoặc tắt mạng thì hàm update chạy
  Future<void> start() async {
    Connectivity connectivity = Connectivity();
    _connectivity = connectivity;
    _subscription = connectivity.onConnectivityChanged.listen(update);
    await refresh();
  }

  // 2. Đọc trạng thái mạng ngay lúc này, dùng trước khi gửi điểm danh
  Future<bool> refresh() async {
    if (_connectivity != null) {
      update(await _connectivity!.checkConnectivity());
    }
    return isOnline;
  }

  // 3. Kết quả là danh sách vì máy có thể vừa bật WiFi vừa bật 4G
  void update(List<ConnectivityResult> results) {
    bool online = !results.contains(ConnectivityResult.none);
    if (online != isOnline) {
      isOnline = online;
      notifyListeners();
    }
  }

  // 4. Đóng app thì ngừng lắng nghe
  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
