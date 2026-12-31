import 'dart:async';

import '../Utils/Network/ApiClient.dart';
import '../Utils/Network/NetworkStatus.dart';
import '../Utils/Network/RealtimeClient.dart';
import '../Utils/Network/TokenStore.dart';
import '../Utils/Parameter.dart';
import 'AttendanceRepository.dart';
import 'AuthRepository.dart';
import 'FaceRepository.dart';
import 'LeaveRepository.dart';
import 'ScheduleRepository.dart';
import 'SurpriseRepository.dart';
import 'TeachingLeaveRepository.dart';

class AppRepositories {
  NetworkStatus network;
  AuthRepository auth;
  ScheduleRepository schedule;
  AttendanceRepository attendance;
  SurpriseRepository surprise;
  LeaveRepository leave;
  TeachingLeaveRepository teachingLeave;
  FaceRepository face;

  // Giữ lại để main.dart gán việc cần làm khi mất server
  ApiClient? apiClient;
  RealtimeClient? realtime;
  StreamSubscription? _subscription;

  AppRepositories({
    required this.network,
    required this.auth,
    required this.schedule,
    required this.attendance,
    required this.surprise,
    required this.leave,
    required this.teachingLeave,
    required this.face,
    this.apiClient,
    this.realtime,
  });

  static AppRepositories create(TokenStore tokens) {
    NetworkStatus network = NetworkStatus();
    ApiClient apiClient = ApiClient(tokens: tokens, network: network);
    RealtimeClient realtime = RealtimeClient(uri: Parameter.webSocketUri(), tokens: tokens);
    AppRepositories repositories = AppRepositories(
      network: network,
      auth: AuthRepository(apiClient, tokens),
      schedule: ScheduleRepository(apiClient),
      attendance: AttendanceRepository(apiClient, realtime),
      surprise: SurpriseRepository(apiClient),
      leave: LeaveRepository(apiClient),
      teachingLeave: TeachingLeaveRepository(apiClient),
      face: FaceRepository(apiClient),
      apiClient: apiClient,
      realtime: realtime,
    );

    apiClient.onSessionExpired = repositories.auth.logout;
    network.start();
    repositories.listen(realtime);
    return repositories;
  }

  void listen(RealtimeClient realtime) {
    auth.changes.addListener(clearData);
    network.addListener(reconnect);
    _subscription = realtime.changed.listen(refreshData);
  }

  void clearData() {
    schedule.clear();
    attendance.clear();
    leave.clear();
  }

  void reconnect() {
    if (network.isOnline) realtime?.retryNow();
  }

  /// Server báo phần dữ liệu nào vừa đổi thì chỉ tải lại phần đó
  void refreshData(String topic) {
    bool all = topic == RealtimeClient.syncTopic;
    if (all || topic == 'schedule') schedule.refresh();
    if (all || topic == 'attendance') attendance.changes.ping();
    if (all || topic == 'leave') leave.changes.ping();
    if (all || topic == 'surprise') surprise.changes.pingThrottled(Duration(seconds: 1));
    if (all || topic == 'requests') face.changes.ping();
  }

  void dispose() {
    _subscription?.cancel();
    auth.changes.removeListener(clearData);
    network.removeListener(reconnect);
    attendance.dispose();
    realtime?.dispose();
    network.dispose();
  }
}
