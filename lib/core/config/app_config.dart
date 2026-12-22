/// Địa chỉ máy chủ lúc build, đổi được bằng --dart-define.
///
/// `flutter run` không thêm gì thì nối tới server chạy trên chính laptop này,
/// vì máy ảo Android gọi laptop qua 10.0.2.2. Điện thoại thật thì bấm "Đổi địa chỉ máy chủ"
/// ở màn đăng nhập, hoặc: flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  factory AppConfig.fromEnvironment() => const AppConfig(apiBaseUrl: _built == '' ? emulatorUrl : _built);

  static const emulatorUrl = 'http://10.0.2.2:3000';
  static const _built = String.fromEnvironment('API_BASE_URL');

  final String apiBaseUrl;

  /// Địa chỉ WebSocket tương ứng: http -> ws, https -> wss, thêm /ws.
  Uri get webSocketUri {
    final base = Uri.parse(apiBaseUrl.trim());
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}/ws',
    );
  }
}
