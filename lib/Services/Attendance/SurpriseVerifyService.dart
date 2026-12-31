import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/FaceStatusModel.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Models/UserModel.dart';
import '../../Repository/FaceRepository.dart';
import '../../Repository/SurpriseRepository.dart';
import '../../Utils/ErrorCodes.dart';
import '../../Utils/ErrorInfo.dart';

enum SurpriseVerifyPhase { loading, ready, needFace, verifying, success, expired, error }

class SurpriseVerifyService extends ChangeNotifier {
  String checkId;
  UserModel user;
  SurpriseRepository _surpriseRepository;
  FaceRepository _faceRepository;

  /// Mở màn chụp khuôn mặt, trả null nếu chưa chụp được
  Future<List<double>?> Function(Duration limit) captureFace;

  SurpriseCheckModel? check;
  SurpriseVerifyPhase phase = SurpriseVerifyPhase.loading;
  String error = '';
  int secondsLeft = 0;
  DateTime? verifiedAt;
  late Timer _timer;
  bool _disposed = false;

  SurpriseVerifyService({
    required this.checkId,
    required this.user,
    required SurpriseRepository surpriseRepository,
    required FaceRepository faceRepository,
    required this.captureFace,
  })  : _surpriseRepository = surpriseRepository,
        _faceRepository = faceRepository {
    _timer = Timer.periodic(Duration(seconds: 1), (timer) => _tick());
    load();
  }

  bool get isActive {
    return check != null && check!.isActive(DateTime.now());
  }

  Future<void> load() async {
    _setPhase(SurpriseVerifyPhase.loading, '');
    ApiResponse<SurpriseCheckModel> response = await _surpriseRepository.getCheck(checkId);
    if (!response.status) {
      _setPhase(SurpriseVerifyPhase.error, response.message);
      return;
    }

    check = response.data;
    secondsLeft = check!.secondsLeft(DateTime.now());
    SurpriseResponseModel? mine = check!.responseFor(user.id);
    if (mine != null && mine.faceMatched) {
      verifiedAt = mine.verifiedAt;
      _setPhase(SurpriseVerifyPhase.success, '');
    } else {
      _setReady();
    }
  }

  void _setReady() {
    if (isActive) {
      _setPhase(SurpriseVerifyPhase.ready, '');
    } else {
      _setPhase(SurpriseVerifyPhase.expired, '');
    }
  }

  Future<void> verify() async {
    if (phase == SurpriseVerifyPhase.verifying) return;
    if (check == null) return load();
    if (!isActive) return _setReady();
    _setPhase(SurpriseVerifyPhase.verifying, '');

    // Bước 1: đã đăng ký khuôn mặt chưa
    ApiResponse<FaceStatusModel> response = await _faceRepository.getStatus();
    if (_disposed) return;
    if (!response.status) return _fail(response);
    if (!response.data!.registered) {
      _setPhase(SurpriseVerifyPhase.needFace, '');
      return;
    }

    // Bước 2: chụp khuôn mặt
    List<double>? face = await captureFace(check!.remaining(DateTime.now()));
    if (face == null) return _setReady();

    // Bước 3: gửi server đối chiếu
    ApiResponse<SurpriseCheckModel> response1 = await _surpriseRepository.verify(checkId, face);
    if (!response1.status) return _fail(response1);
    check = response1.data;
    verifiedAt = DateTime.now();
    SurpriseResponseModel? mine = check!.responseFor(user.id);
    if (mine != null) verifiedAt = mine.verifiedAt;
    _setPhase(SurpriseVerifyPhase.success, '');
  }

  void _fail(ApiResponse response) {
    String message = response.message;
    if (response.code == ErrorCodes.faceMismatch) {
      message = describeError(response.code).message;
    }
    if (isActive) {
      _setPhase(SurpriseVerifyPhase.error, message);
    } else {
      _setPhase(SurpriseVerifyPhase.expired, message);
    }
  }

  void dismissNeedFace() {
    if (phase == SurpriseVerifyPhase.needFace) _setReady();
  }

  void _setPhase(SurpriseVerifyPhase value, String message) {
    if (_disposed) return;
    phase = value;
    error = message;
    notifyListeners();
  }

  void _tick() {
    if (check == null) return;
    int left = check!.secondsLeft(DateTime.now());
    if (left == secondsLeft) return;
    secondsLeft = left;
    bool sending = phase == SurpriseVerifyPhase.verifying || phase == SurpriseVerifyPhase.success;
    if (left == 0 && !sending) {
      phase = SurpriseVerifyPhase.expired;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer.cancel();
    super.dispose();
  }
}
