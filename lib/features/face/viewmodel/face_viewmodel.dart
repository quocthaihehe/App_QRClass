import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

enum FacePhase { loading, notRegistered, capturing, registered }

/// Đăng ký khuôn mặt (mô phỏng): đi qua 3 bước nhìn thẳng, quay trái, quay phải.
/// Bản thật sẽ lấy khung hình từ camera và lưu embedding trên máy.
class FaceViewModel extends ChangeNotifier {
  FaceViewModel({required this.user, required FaceRepository face}) : _face = face {
    _init();
  }

  static const List<String> steps = [
    'Nhìn thẳng vào camera',
    'Quay mặt sang trái',
    'Quay mặt sang phải',
  ];

  final AppUser user;
  final FaceRepository _face;
  bool _disposed = false;

  FacePhase phase = FacePhase.loading;
  int step = 0;

  Future<void> _init() async {
    final ok = await _face.isRegistered(user.id);
    if (_disposed) return;
    phase = ok ? FacePhase.registered : FacePhase.notRegistered;
    notifyListeners();
  }

  Future<void> start() async {
    if (phase == FacePhase.capturing) return;
    phase = FacePhase.capturing;
    step = 0;
    notifyListeners();
    for (var i = 0; i < steps.length; i++) {
      step = i;
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (_disposed) return;
    }
    await _face.register(user.id);
    if (_disposed) return;
    phase = FacePhase.registered;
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
