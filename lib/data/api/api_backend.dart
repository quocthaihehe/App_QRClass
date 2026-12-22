import 'dart:async';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/network_status.dart';
import '../../core/network/token_store.dart';
import 'api_leave_repository.dart';
import 'api_repositories.dart';
import 'api_surprise_repository.dart';
import 'realtime_client.dart';

/// Các repository chạy với server, cùng dây nối giữa chúng:
/// server báo phần nào đổi thì repository đó báo màn hình tải lại, đổi tài khoản thì xóa dữ liệu
/// đã nhớ, có mạng lại thì nối WebSocket ngay.
class ApiBackend {
  ApiBackend({required AppConfig config, required TokenStore tokens, required this.network}) {
    final client = ApiClient(
      baseUrl: config.apiBaseUrl.trim(),
      tokens: tokens,
      network: network,
      onSessionExpired: () => auth.expireSession(),
    );
    auth = ApiAuthRepository(client, tokens);
    realtime = RealtimeClient(uri: config.webSocketUri, tokens: tokens);
    schedule = ApiScheduleRepository(client);
    attendance = ApiAttendanceRepository(client, realtime);
    surprise = ApiSurpriseCheckRepository(client);
    leave = ApiLeaveRepository(client);
    face = ApiFaceRepository(client);

    auth.changes.addListener(_onSession);
    network.addListener(_onNetwork);
    _changed = realtime.changed.listen(_onChanged);
  }

  final NetworkStatus network;
  late final ApiAuthRepository auth;
  late final RealtimeClient realtime;
  late final ApiScheduleRepository schedule;
  late final ApiAttendanceRepository attendance;
  late final ApiSurpriseCheckRepository surprise;
  late final ApiLeaveRepository leave;
  late final ApiFaceRepository face;
  late final StreamSubscription<String> _changed;

  void _onSession() {
    schedule.clear();
    attendance.clear();
    leave.clear();
  }

  void _onNetwork() {
    if (network.isOnline) realtime.retryNow();
  }

  void _onChanged(String topic) {
    final all = topic == RealtimeClient.syncTopic;
    if (all || topic == 'schedule') schedule.refresh();
    if (all || topic == 'attendance') attendance.refresh();
    if (all || topic == 'leave') leave.refresh();
    if (all || topic == 'surprise') surprise.refresh();
    if (all || topic == 'requests') face.refresh();
  }

  void dispose() {
    network.removeListener(_onNetwork);
    auth.changes.removeListener(_onSession);
    _changed.cancel();
    attendance.dispose();
    realtime.dispose();
  }
}
