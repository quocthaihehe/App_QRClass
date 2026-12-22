import '../core/config/app_config.dart';
import '../core/network/network_status.dart';
import '../core/network/token_store.dart';
import '../features/face/face_capture.dart';
import 'api/api_backend.dart';
import 'api/realtime_client.dart';
import 'repositories/repositories.dart';

/// Gom các repository app dùng. ViewModel và View không cần biết dữ liệu đến từ đâu.
class AppRepositories {
  AppRepositories({
    required this.config,
    required this.network,
    required this.auth,
    required this.schedule,
    required this.attendance,
    required this.surpriseChecks,
    required this.leave,
    required this.face,
    required this.faceCapture,
    this.realtime,
    void Function()? onDispose,
  }) : _onDispose = onDispose;

  final AppConfig config;
  final NetworkStatus network;
  final AuthRepository auth;
  final ScheduleRepository schedule;
  final AttendanceRepository attendance;
  final SurpriseCheckRepository surpriseChecks;
  final LeaveRepository leave;
  final FaceRepository face;
  final FaceCapture faceCapture;
  final RealtimeClient? realtime;
  final void Function()? _onDispose;

  void dispose() {
    _onDispose?.call();
    network.dispose();
  }

  static AppRepositories api(AppConfig config, TokenStore tokens) {
    final backend = ApiBackend(config: config, tokens: tokens, network: NetworkStatus());
    return AppRepositories(
      config: config,
      network: backend.network,
      auth: backend.auth,
      schedule: backend.schedule,
      attendance: backend.attendance,
      surpriseChecks: backend.surprise,
      leave: backend.leave,
      face: backend.face,
      faceCapture: const CameraFaceCapture(),
      realtime: backend.realtime,
      onDispose: backend.dispose,
    );
  }
}
