import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._repo) : _user = _repo.currentUser {
    _repo.changes.addListener(_sync);
  }

  final AuthRepository _repo;
  AppUser? _user;
  bool _loading = false;
  String? _error;
  String? _errorCode;
  bool _deviceChangeSent = false;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get loading => _loading;
  String? get error => _error;
  String? get errorCode => _errorCode;

  /// Tài khoản đã gắn với máy khác: màn đăng nhập hiện nút gửi yêu cầu đổi máy.
  bool get deviceBlocked =>
      _errorCode == ErrorCodes.deviceMismatch || _errorCode == ErrorCodes.deviceChangePending;
  bool get deviceChangePending =>
      _deviceChangeSent || _errorCode == ErrorCodes.deviceChangePending;

  /// Token hết hạn (server trả AUTH_REQUIRED) thì repository xóa phiên;
  /// đồng bộ lại để router đưa về màn đăng nhập.
  void _sync() {
    final u = _repo.currentUser;
    if (u?.id != _user?.id) {
      _user = u;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    if (_loading) return false;
    if (email.trim().isEmpty || password.isEmpty) {
      _error = 'Nhập email hoặc mã số và mật khẩu.';
      _errorCode = null;
      notifyListeners();
      return false;
    }
    _loading = true;
    _error = null;
    _errorCode = null;
    _deviceChangeSent = false;
    notifyListeners();
    try {
      _user = await _repo.login(email, password);
      _loading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _error = _messageFor(e);
      _errorCode = e.code;
      _loading = false;
      notifyListeners();
      return false;
    } catch (e) {
      // Lỗi ngoài dự kiến (bộ nhớ an toàn, dữ liệu lạ): không để nút đăng nhập quay mãi.
      debugPrint('Đăng nhập lỗi: $e');
      _error = 'Có lỗi khi đăng nhập, hãy thử lại.';
      _errorCode = ErrorCodes.unknown;
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  String _messageFor(AuthException e) => switch (e.code) {
        ErrorCodes.deviceMismatch =>
          'Tài khoản này đã gắn với một điện thoại khác. Gửi yêu cầu đổi máy để giảng viên duyệt.',
        ErrorCodes.deviceChangePending =>
          'Yêu cầu đổi sang máy này đang chờ giảng viên duyệt.',
        ErrorCodes.networkOffline => 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.',
        ErrorCodes.networkTimeout => 'Máy chủ phản hồi chậm, thử lại sau ít phút.',
        _ => e.message,
      };

  Future<void> requestDeviceChange(String email, String password) async {
    _loading = true;
    notifyListeners();
    try {
      await _repo.requestDeviceChange(email, password);
      _deviceChangeSent = true;
      _error = 'Đã gửi yêu cầu đổi máy. Đăng nhập lại sau khi giảng viên duyệt.';
    } on AuthException catch (e) {
      _error = _messageFor(e);
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> logout() async {
    await _repo.logout();
    _user = null;
    _error = null;
    _errorCode = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _repo.changes.removeListener(_sync);
    super.dispose();
  }
}
