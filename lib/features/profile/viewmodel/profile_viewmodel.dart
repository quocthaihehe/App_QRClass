import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({required this.user, required FaceRepository face}) : _face = face {
    _face.changes.addListener(load);
    load();
  }

  final AppUser user;
  final FaceRepository _face;
  bool _disposed = false;

  bool faceRegistered = false;

  Future<void> load() async {
    final ok = await _face.isRegistered(user.id);
    if (_disposed) return;
    faceRegistered = ok;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _face.changes.removeListener(load);
    super.dispose();
  }
}
