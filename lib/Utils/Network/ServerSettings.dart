import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Parameter.dart';

class ServerSettings {
  static const String key = 'qrclass.server_url';
  static const int defaultPort = 3000;

  SharedPreferences prefs;

  Future<void> Function() onChanged;

  ServerSettings(this.prefs, {required this.onChanged});

  /// 192.168.1.10 thành http://192.168.1.10:3000, sai dạng thì trả null
  static String? normalize(String input) {
    String text = input.trim();
    if (text == '' || text.contains(' ')) return null;
    if (!text.contains('://')) {
      text = 'http://$text';
    }

    Uri? uri = Uri.tryParse(text);
    if (uri == null || uri.host == '') return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;

    if (uri.hasPort) return '${uri.scheme}://${uri.host}:${uri.port}';
    if (uri.scheme == 'https') return 'https://${uri.host}';
    return 'http://${uri.host}:$defaultPort';
  }

  /// Thử gọi máy chủ, được thì lưu. Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> connect(String input) async {
    String? url = normalize(input);
    if (url == null) return 'Địa chỉ chưa đúng. Ví dụ: 192.168.1.10:3000';

    Dio dio = Dio(BaseOptions(
      connectTimeout: Duration(seconds: 5),
      receiveTimeout: Duration(seconds: 5),
    ));
    try {
      Response response = await dio.get('$url${Parameter.health}');
      if (response.data is! Map || response.data['status'] != true) {
        return 'Địa chỉ này không phải máy chủ QRClass.';
      }
    } on DioException {
      return 'Không kết nối được $url. Kiểm tra server đang chạy, hai máy cùng WiFi và tường lửa Windows.';
    }

    await prefs.setString(key, url);
    await onChanged();
    return '';
  }
}
