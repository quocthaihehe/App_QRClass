import 'package:flutter/foundation.dart';

import '../../../data/repositories/repositories.dart';

/// Giảng viên duyệt yêu cầu đổi điện thoại của sinh viên lớp mình.
class DeviceChangesViewModel extends ChangeNotifier {
  DeviceChangesViewModel(this._auth) {
    load();
  }

  final AuthRepository _auth;
  bool _disposed = false;

  List<DeviceChangeRequest> items = const [];
  bool loading = true;
  String? error;
  final Set<String> busy = <String>{};

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final list = await _auth.pendingDeviceChanges();
      if (_disposed) return;
      items = list;
    } on AuthException catch (e) {
      error = e.message;
    }
    loading = false;
    if (!_disposed) notifyListeners();
  }

  /// Trả câu báo lỗi nếu không duyệt được.
  Future<String?> review(DeviceChangeRequest r, {required bool approve}) async {
    busy.add(r.id);
    notifyListeners();
    try {
      await _auth.reviewDeviceChange(r.id, approve: approve);
      items = items.where((e) => e.id != r.id).toList();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } finally {
      busy.remove(r.id);
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
