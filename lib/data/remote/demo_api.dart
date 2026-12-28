import 'dart:convert';
import 'dart:io';

/// Lỗi có câu thông báo để hiện cho người dùng.
class AppException implements Exception {
  const AppException(this.message);

  final String message; // nội dung thông báo

  @override
  String toString() => message;
}

/// Nơi duy nhất app gọi tới máy chủ (backend Java).
class DemoApi {
  DemoApi._(); // hàm tạo riêng tư: bên ngoài không tự tạo thêm được

  /// Cả app dùng chung một đối tượng này.
  static final instance = DemoApi._();

  /// Địa chỉ máy chủ. run-frontend.bat truyền vào khi chạy app;
  /// 10.0.2.2 là cách máy ảo Android gọi tới máy tính đang chạy nó.
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  String? _token; // mã đăng nhập máy chủ cấp; null là chưa đăng nhập

  /// Gửi yêu cầu và trả về dữ liệu JSON.
  /// Ví dụ: request('POST', '/login', {'email': ..., 'password': ...})
  Future<dynamic> request(String method, String path, [Map<String, dynamic>? body]) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(method, Uri.parse(url(path))); // mở kết nối
      request.headers.contentType = ContentType.json; // báo là gửi dữ liệu JSON
      authHeaders.forEach(request.headers.set); // kèm mã đăng nhập
      if (body != null) request.write(jsonEncode(body)); // gửi dữ liệu
      final response = await request.close(); // chờ máy chủ trả lời
      final text = await utf8.decoder.bind(response).join(); // đọc toàn bộ nội dung
      final data = jsonDecode(text); // đổi chữ JSON thành Map hoặc List
      if (response.statusCode >= 400) {
        throw AppException(data['error'] ?? 'Lỗi máy chủ'); // máy chủ báo lỗi
      }
      return data;
    } on IOException {
      throw const AppException('Không kết nối được máy chủ tại $baseUrl');
    } finally {
      client.close(); // luôn đóng kết nối
    }
  }

  /// Đăng nhập, ghi nhớ mã đăng nhập và trả về id người dùng.
  Future<String> login(String email, String password) async {
    final data = await request('POST', '/login', {'email': email, 'password': password});
    _token = data['token'];
    return data['userId'];
  }

  /// Quên mã đăng nhập.
  void logout() => _token = null;

  /// Địa chỉ đầy đủ của một chức năng trên máy chủ.
  String url(String path) => '$baseUrl/api$path';

  /// Header chứng minh đã đăng nhập, cũng dùng khi tải ảnh minh chứng.
  Map<String, String> get authHeaders {
    if (_token == null) return {};
    return {'Authorization': 'Bearer $_token'};
  }
}
