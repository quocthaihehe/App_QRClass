import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

/// Trạng thái khuôn mặt của sinh viên và việc gửi khuôn mặt mới lên server.
class FaceViewModel extends ChangeNotifier {
  FaceViewModel({required this.user, required FaceRepository face}) : _face = face {
    load();
  }

  final AppUser user;
  final FaceRepository _face;
  bool _disposed = false;

  FaceStatus? status;
  bool busy = false;
  String? error;

  Future<void> load() => _run(() => _face.status(user.id));

  Future<void> save(List<double> face) => _run(() => _face.register(user.id, face));

  Future<void> _run(Future<FaceStatus> Function() call) async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      status = await call();
    } on AttendanceException catch (e) {
      error = e.message;
    }
    busy = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
