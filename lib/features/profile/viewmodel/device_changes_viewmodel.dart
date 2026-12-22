import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../data/repositories/repositories.dart';

/// Giảng viên duyệt yêu cầu đổi điện thoại và đổi khuôn mặt của sinh viên lớp mình.
class DeviceChangesViewModel extends ChangeNotifier {
  DeviceChangesViewModel(this._auth, this._face) {
    load();
  }

  final AuthRepository _auth;
  final FaceRepository _face;
  bool _disposed = false;

  List<ChangeRequest> items = const [];
  bool loading = true;
  String? error;
  final Set<String> busy = <String>{};

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final lists = await Future.wait([_auth.pendingDeviceChanges(), _face.pendingChanges()]);
      items = [for (final list in lists) ...list]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } on RepositoryException catch (e) {
      error = describeLoadError(e);
    }
    loading = false;
    if (!_disposed) notifyListeners();
  }

  /// Trả câu báo lỗi nếu không duyệt được.
  Future<String?> review(ChangeRequest r, {required bool approve}) async {
    busy.add(r.id);
    notifyListeners();
    try {
      switch (r.kind) {
        case ChangeKind.device:
          await _auth.reviewDeviceChange(r.id, approve: approve);
        case ChangeKind.face:
          await _face.reviewChange(r.id, approve: approve);
      }
      items = items.where((e) => e.id != r.id).toList();
      return null;
    } on RepositoryException catch (e) {
      return describeLoadError(e);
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
