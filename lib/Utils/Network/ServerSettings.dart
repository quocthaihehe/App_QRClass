import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Parameter.dart';
import 'ServerFinder.dart';

/// Chọn địa chỉ server cho app: tự dò trước, nhập tay chỉ để dự phòng
class ServerSettings {
  static const String key = 'qrclass.server_url';
  static const int defaultPort = 3000;

  SharedPreferences prefs;

  /// Mở lại app với địa chỉ mới, gán trong main.dart
  Future<void> Function() onChanged;

  ServerFinder finder;

  /// Đang dò dở thì không dò thêm lượt nữa
  bool searching = false;

  ServerSettings(this.prefs, {required this.onChanged, required this.finder});

  /// Bản web và bản đóng gói có sẵn địa chỉ thì không dò
  static bool get canSearch {
    return !kIsWeb && !Parameter.hasFixedUrl;
  }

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

  // 1. Hỏi thử một địa chỉ có phải server QRClass không

  /// Trả câu báo lỗi, đúng là server thì trả chuỗi rỗng
  Future<String> checkServer(String url, Duration timeout) async {
    Dio dio = Dio(BaseOptions(connectTimeout: timeout, receiveTimeout: timeout));
    try {
      Response response = await dio.get('$url${Parameter.health}');
      if (response.data is! Map || response.data['status'] != true) {
        return 'Địa chỉ này không phải máy chủ QRClass.';
      }
    } on DioException {
      return 'Không kết nối được $url. Kiểm tra server đang chạy, hai máy cùng WiFi và tường lửa Windows.';
    }
    return '';
  }

  // 2. Tự dò server

  /// Thử lần lượt các địa chỉ có thể đúng, trả địa chỉ đầu tiên gọi được
  Future<String?> findServer() async {
    // Dò thì chờ ngắn, địa chỉ sai không làm người dùng đợi lâu
    Duration timeout = Duration(milliseconds: 1500);

    // Địa chỉ biết trước: cáp USB, lần dùng gần nhất, máy ảo
    List<String> urls = [Parameter.usbUrl];
    String? savedUrl = prefs.getString(key);
    if (savedUrl != null) {
      urls.add(savedUrl);
    }
    urls.add(Parameter.emulatorUrl);

    for (String url in urls) {
      String error = await checkServer(url, timeout);
      if (error == '') return url;
    }

    // Không địa chỉ nào đúng thì hỏi cả mạng WiFi
    List<String> foundUrls = await finder.search();
    for (String url in foundUrls) {
      String error = await checkServer(url, timeout);
      if (error == '') return url;
    }
    return null;
  }

  /// Dò một lượt, tìm thấy thì mở app và trả true
  Future<bool> autoConnect() async {
    if (searching) return false;
    searching = true;
    String? url = await findServer();
    searching = false;
    if (url == null) return false;
    await useServer(url);
    return true;
  }

  /// Đang dùng mà mất server: laptop đổi IP hoặc vừa rút cáp thì chuyển sang địa chỉ mới
  Future<void> serverLost() async {
    if (searching) return;
    searching = true;
    String? url = await findServer();
    searching = false;
    // Vẫn là địa chỉ cũ thì không mở lại app, tránh mất thao tác đang làm
    if (url == null || url == Parameter.baseUrl) return;
    await useServer(url);
  }

  // 3. Nhập tay, dùng khi mạng WiFi chặn việc dò

  /// Thử gọi máy chủ, được thì lưu. Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> connect(String input) async {
    String? url = normalize(input);
    if (url == null) return 'Địa chỉ chưa đúng. Ví dụ: 192.168.1.10:3000';

    String error = await checkServer(url, Duration(seconds: 5));
    if (error != '') return error;
    await useServer(url);
    return '';
  }

  // 4. Dùng địa chỉ vừa chọn

  Future<void> useServer(String url) async {
    Parameter.baseUrl = url;
    // Địa chỉ USB và máy ảo luôn được thử sẵn nên không cần lưu
    if (url != Parameter.usbUrl && url != Parameter.emulatorUrl) {
      await prefs.setString(key, url);
    }
    await onChanged();
  }
}
