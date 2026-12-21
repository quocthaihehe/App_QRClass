import 'dart:convert';
import 'dart:io';

class DemoApi {
  DemoApi._();
  static final instance = DemoApi._();
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );
  String? _token;

  Future<dynamic> request(String method, String path, [Map<String, dynamic>? body]) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl(method, Uri.parse('$baseUrl/api$path'));
      req.headers.contentType = ContentType.json;
      if (_token != null) req.headers.set('Authorization', 'Bearer $_token');
      if (body != null) req.write(jsonEncode(body));
      final response = await req.close();
      final raw = await utf8.decoder.bind(response).join();
      final data = jsonDecode(raw);
      if (response.statusCode >= 400) {
        throw DemoApiException((data as Map)['error']?.toString() ?? 'Lỗi máy chủ');
      }
      return data;
    } on SocketException {
      throw DemoApiException('Không kết nối được backend tại $baseUrl');
    } finally {
      client.close();
    }
  }

  Future<void> login(String email, String password) async {
    final data = await request('POST', '/login', {'email': email, 'password': password});
    _token = data['token'] as String;
  }

  void logout() => _token = null;
  bool get loggedIn => _token != null;
}

class DemoApiException implements Exception {
  const DemoApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
