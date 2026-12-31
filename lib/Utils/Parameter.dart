class Parameter {
  // Kích thước màn hình, giá trị thật được gán trong App.dart
  static double width = 400;
  static double heigh = 800;

  // Địa chỉ server. 10.0.2.2 là máy tính khi nhìn từ máy ảo Android
  static const String emulatorUrl = 'http://10.0.2.2:3000';
  static String baseUrl = const String.fromEnvironment('API_BASE_URL', defaultValue: emulatorUrl);

  // Đường dẫn các API
  static const String health = '/health';
  static const String login = '/auth/login';
  static const String requestDeviceChange = '/auth/device-change';
  static const String deviceChanges = '/device-changes';
  static const String faceChanges = '/face-changes';
  static const String myFace = '/me/face';
  static const String myAttendance = '/me/attendance';
  static const String sessions = '/sessions';
  static const String counts = '/attendance/counts';
  static const String scan = '/checkins/scan';
  static const String checkIn = '/checkins';
  static const String leaves = '/leaves';
  static const String surprise = '/surprise';

  static Uri webSocketUri() {
    String url = baseUrl;
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return Uri.parse('${url.replaceFirst('http', 'ws')}/ws');
  }
}
