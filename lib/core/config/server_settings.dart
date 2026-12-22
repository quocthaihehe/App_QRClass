import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Địa chỉ máy chủ do người dùng nhập, thay cho địa chỉ đặt lúc build.
/// Đổi WiFi thì IP của laptop đổi theo, nhờ vậy không phải cài lại app.
class ServerSettings {
  ServerSettings(this._prefs, {required this.onChanged});

  static const _key = 'qrclass.server_url';
  static const defaultPort = 3000;

  final SharedPreferences _prefs;

  /// Khởi động lại app với địa chỉ mới.
  final Future<void> Function() onChanged;

  static String? saved(SharedPreferences prefs) => prefs.getString(_key);

  /// "192.168.1.10" thành "http://192.168.1.10:3000". Trả null nếu không phải địa chỉ hợp lệ.
  static String? normalize(String input) {
    var text = input.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
    if (!text.contains('://')) text = 'http://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final port = uri.hasPort || uri.isScheme('https') ? uri.port : defaultPort;
    return uri.isScheme('https') && !uri.hasPort
        ? 'https://${uri.host}'
        : '${uri.scheme}://${uri.host}:$port';
  }

  /// Gọi thử máy chủ rồi mới lưu. Trả câu báo lỗi nếu chưa dùng được.
  Future<String?> connect(String input, {Dio? dio}) async {
    final url = normalize(input);
    if (url == null) return 'Địa chỉ chưa đúng. Ví dụ: 192.168.1.10:3000';
    final client = dio ??
        Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ));
    try {
      final res = await client.get<dynamic>('$url/health');
      if (res.data is! Map || (res.data as Map)['ok'] != true) {
        return 'Địa chỉ này không phải máy chủ QRClass.';
      }
    } on DioException {
      return 'Không kết nối được $url. Kiểm tra server đang chạy, hai máy cùng WiFi và tường lửa Windows.';
    }
    await _prefs.setString(_key, url);
    await onChanged();
    return null;
  }
}
