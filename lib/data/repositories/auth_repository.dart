import '../mock/mock_seed.dart';
import '../models/app_user.dart';
import '../remote/demo_api.dart';

/// Đăng nhập và đăng xuất.
class AuthRepository {
  final _api = DemoApi.instance;

  /// Đăng nhập qua máy chủ rồi lấy thông tin người dùng. Sai thì ném [AppException].
  Future<AppUser> login(String email, String password) async {
    final userId = await _api.login(email.trim(), password); // máy chủ kiểm tra mật khẩu
    final user = MockSeed.userById(userId); // tên, mã số nằm trong dữ liệu mẫu của app
    if (user == null) throw const AppException('Tài khoản không có trong dữ liệu mẫu.');
    return user;
  }

  void logout() => _api.logout();
}
