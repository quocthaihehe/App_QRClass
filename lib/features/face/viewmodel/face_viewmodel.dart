import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

enum FacePhase { loading, notRegistered, capturing, registered }

/// Chụp khuôn mặt, tạo embedding trên thiết bị và đăng ký với backend demo.
class FaceViewModel extends ChangeNotifier {
  FaceViewModel({required this.user, required FaceRepository face}) : _face = face {
    _init();
  }

  final AppUser user;
  final FaceRepository _face;
  bool _disposed = false;

  FacePhase phase = FacePhase.loading;
  String? error;

  Future<void> _init() async {
    final ok = await _face.isRegistered(user.id);
    if (_disposed) return;
    phase = ok ? FacePhase.registered : FacePhase.notRegistered;
    notifyListeners();
  }

  Future<void> start(List<double> embedding) async {
    if (phase == FacePhase.capturing) return;
    phase = FacePhase.capturing;
    notifyListeners();
    try {
      await _face.register(user.id, embedding);
      if (_disposed) return;
      phase = await _face.isRegistered(user.id)
          ? FacePhase.registered : FacePhase.notRegistered;
      error = null;
    } catch (e) {
      if (_disposed) return;
      phase = FacePhase.notRegistered;
      error = e.toString();
    }
    notifyListeners();
  }

  Future<void> redo() async {
    await _face.reset(user.id);
    if (_disposed) return;
    phase = FacePhase.notRegistered;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
