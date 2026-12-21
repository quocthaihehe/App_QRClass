/// Cấu hình lúc build, truyền bằng --dart-define.
///
/// Chạy với server thật (điện thoại cùng WiFi với laptop chạy server):
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
/// Máy ảo Android gọi laptop qua địa chỉ 10.0.2.2:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
/// Không truyền API_BASE_URL thì app chạy bằng dữ liệu giả trên máy (Mock).
class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  /// Đọc từ --dart-define. Rỗng nghĩa là dùng Mock.
  factory AppConfig.fromEnvironment() =>
      const AppConfig(apiBaseUrl: String.fromEnvironment('API_BASE_URL'));

  const AppConfig.mock() : apiBaseUrl = '';

  final String apiBaseUrl;

  bool get useMock => apiBaseUrl.trim().isEmpty;

  /// Địa chỉ WebSocket tương ứng: http -> ws, https -> wss, thêm /ws.
  Uri get webSocketUri {
    final base = Uri.parse(apiBaseUrl.trim());
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}/ws',
    );
  }
}
