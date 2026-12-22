import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({required this.user, required FaceRepository face}) : _face = face {
    if (user.role != UserRole.student) return;
    _face.changes.addListener(load);
    load();
  }

  final AppUser user;
  final FaceRepository _face;
  bool _disposed = false;

  /// Null khi chưa hỏi được server.
  FaceStatus? faceStatus;

  Future<void> load() async {
    try {
      faceStatus = await _face.status(user.id);
    } on AttendanceException {
      return;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _face.changes.removeListener(load);
    super.dispose();
  }
}
