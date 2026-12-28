import '../../../core/utils/base_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/auth_repository.dart';

/// Giữ người dùng đang đăng nhập. Router theo dõi lớp này để chuyển màn hình.
class AuthViewModel extends BaseViewModel {
  AuthViewModel(this._auth);

  final AuthRepository _auth;

  AppUser? user; // null là chưa đăng nhập
  bool loading = false; // đang chờ máy chủ trả lời
  String? error; // thông báo lỗi, null là không có lỗi

  bool get isLoggedIn => user != null;

  Future<void> login(String email, String password) async {
    loading = true; // hiện vòng xoay trên nút
    error = null; // xóa lỗi cũ
    notifyListeners();
    try {
      user = await _auth.login(email, password);
    } on AppException catch (e) {
      error = e.message; // sai mật khẩu hoặc mất kết nối
    }
    loading = false;
    notifyListeners();
  }

  void logout() {
    _auth.logout();
    user = null; // router thấy null sẽ về màn đăng nhập
    notifyListeners();
  }
}
