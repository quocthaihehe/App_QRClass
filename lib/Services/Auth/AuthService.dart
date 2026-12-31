import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/UserModel.dart';
import '../../Repository/AuthRepository.dart';
import '../../Utils/ErrorCodes.dart';

class AuthService extends ChangeNotifier {
  AuthRepository _authRepository;

  UserModel? user;
  bool loading = false;
  String error = '';
  String errorCode = '';
  bool deviceChangeSent = false;

  AuthService(this._authRepository) {
    user = _authRepository.currentUser;
    _authRepository.changes.addListener(_checkSession);
  }

  bool get isLoggedIn {
    return user != null;
  }

  bool get deviceBlocked {
    return errorCode == ErrorCodes.deviceMismatch || errorCode == ErrorCodes.deviceChangePending;
  }

  bool get deviceChangePending {
    return deviceChangeSent || errorCode == ErrorCodes.deviceChangePending;
  }

  /// Hết phiên thì user thành null, router tự đưa về màn đăng nhập
  void _checkSession() {
    if (_authRepository.currentUser == null && user != null) {
      user = null;
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    if (loading) return;
    errorCode = '';
    deviceChangeSent = false;
    if (email.trim() == '' || password == '') {
      error = 'Nhập email hoặc mã số và mật khẩu.';
      notifyListeners();
      return;
    }

    loading = true;
    error = '';
    notifyListeners();

    ApiResponse<UserModel> response = await _authRepository.login(email, password);
    loading = false;
    if (response.status) {
      user = response.data;
    } else {
      errorCode = response.code;
      error = errorMessage(response);
    }
    notifyListeners();
  }

  String errorMessage(ApiResponse response) {
    if (response.code == ErrorCodes.deviceMismatch) {
      return 'Tài khoản này đã gắn với một điện thoại khác. Gửi yêu cầu đổi máy để giảng viên duyệt.';
    }
    if (response.code == ErrorCodes.deviceChangePending) {
      return 'Yêu cầu đổi sang máy này đang chờ giảng viên duyệt.';
    }
    return response.message;
  }

  Future<void> requestDeviceChange(String email, String password) async {
    loading = true;
    notifyListeners();

    ApiResponse response = await _authRepository.requestDeviceChange(email, password);
    loading = false;
    if (response.status) {
      deviceChangeSent = true;
      error = 'Đã gửi yêu cầu đổi máy. Đăng nhập lại sau khi giảng viên duyệt.';
    } else {
      error = errorMessage(response);
    }
    notifyListeners();
  }

  Future<void> logout() async {
    error = '';
    errorCode = '';
    await _authRepository.logout();
  }

  @override
  void dispose() {
    _authRepository.changes.removeListener(_checkSession);
    super.dispose();
  }
}
