import '../core/config/app_config.dart';
import '../core/location/location_service.dart';
import '../core/network/api_client.dart';
import '../core/network/network_status.dart';
import '../core/network/token_store.dart';
import 'api/api_repositories.dart';
import 'api/realtime_client.dart';
import 'mock/mock_database.dart';
import 'mock/mock_repositories.dart';
import 'repositories/repositories.dart';

/// Gom các repository app dùng. Chọn Mock hay API ở một chỗ duy nhất,
/// ViewModel và View không cần biết dữ liệu đến từ đâu.
class AppRepositories {
  AppRepositories._({
    required this.config,
    required this.network,
    required this.location,
    required this.auth,
    required this.schedule,
    required this.attendance,
    required this.surpriseChecks,
    required this.leave,
    required this.face,
    this.realtime,
  });

  final AppConfig config;
  final NetworkStatus network;
  final LocationService location;
  final AuthRepository auth;
  final ScheduleRepository schedule;
  final AttendanceRepository attendance;
  final SurpriseCheckRepository surpriseChecks;
  final LeaveRepository leave;
  final FaceRepository face;
  final RealtimeClient? realtime;

  /// Toàn bộ dữ liệu giả trên máy, không cần server.
  factory AppRepositories.mock(
    MockDatabase db, {
    NetworkStatus? network,
    LocationService? location,
  }) =>
      AppRepositories._(
        config: const AppConfig.mock(),
        network: network ?? NetworkStatus.alwaysOnline(),
        location: location ?? DeviceLocationService(),
        auth: MockAuthRepository(db),
        schedule: MockScheduleRepository(db),
        attendance: MockAttendanceRepository(db),
        surpriseChecks: MockSurpriseCheckRepository(db),
        leave: MockLeaveRepository(db),
        face: MockFaceRepository(db),
      );

  /// Đăng nhập, lịch học và điểm danh qua server. Điểm danh bất ngờ, đơn nghỉ và
  /// khuôn mặt vẫn dùng Mock cho tới bước 4 và 5 của kế hoạch.
  static Future<AppRepositories> api(AppConfig config, MockDatabase db) async {
    final tokens = await TokenStore.open();
    final network = NetworkStatus();
    late final ApiAuthRepository auth;
    final client = ApiClient(
      baseUrl: config.apiBaseUrl.trim(),
      tokens: tokens,
      network: network,
      onSessionExpired: () => auth.expireSession(),
    );
    auth = ApiAuthRepository(client, tokens);
    final realtime = RealtimeClient(uri: config.webSocketUri, tokens: tokens);
    return AppRepositories._(
      config: config,
      network: network,
      location: DeviceLocationService(),
      auth: auth,
      schedule: ApiScheduleRepository(client),
      attendance: ApiAttendanceRepository(client, tokens, realtime),
      surpriseChecks: MockSurpriseCheckRepository(db),
      leave: MockLeaveRepository(db),
      face: MockFaceRepository(db),
      realtime: realtime,
    );
  }
}
