import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_error.dart';
import '../../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/class_session.dart';
import '../models/surprise_check.dart';
import '../repositories/repositories.dart';
import 'api_support.dart';

/// Điểm danh bất ngờ qua server. Server báo qua WebSocket khi có lượt mới hoặc có người xác thực,
/// app hỏi lại dữ liệu lúc đó.
class ApiSurpriseCheckRepository implements SurpriseCheckRepository {
  ApiSurpriseCheckRepository(this._api);

  final ApiClient _api;
  final _changes = Changes();

  @override
  Listenable get changes => _changes;

  /// Nhiều sinh viên xác thực cùng lúc thì chỉ báo mỗi giây một lần.
  void refresh() => _changes.pingThrottled(const Duration(seconds: 1));

  List<SurpriseCheck> _checks(dynamic data) => listOf(data).map(SurpriseCheck.fromServer).toList();

  /// Thời hạn do server quyết định, [durationSeconds] chỉ dùng trong test.
  @override
  Future<SurpriseCheck> trigger({
    required ClassSession session,
    required AppUser lecturer,
    int durationSeconds = SurpriseCheck.defaultDurationSeconds,
  }) =>
      guard(() async {
        final check = SurpriseCheck.fromServer(
          mapOf(await _api.post('/sessions/${session.id}/surprise')),
        );
        _changes.ping();
        return check;
      });

  @override
  Future<SurpriseCheck?> latestForSession(String sessionId) => guard(
        () async => _checks(await _api.get('/sessions/$sessionId/surprise')).firstOrNull,
      );

  @override
  Future<SurpriseCheck?> byId(String id) =>
      guard(() async => SurpriseCheck.fromServer(mapOf(await _api.get('/surprise/$id'))));

  @override
  Future<SurpriseCheck?> activeForStudent(AppUser student, DateTime now) =>
      guard(() async => _checks(await _api.get('/surprise')).firstOrNull);

  @override
  Future<List<SurpriseCheck>> forLecturer(String lecturerId) =>
      guard(() async => _checks(await _api.get('/surprise')));

  @override
  Future<SurpriseCheck> submitVerification({
    required String checkId,
    required AppUser student,
    required List<double> face,
  }) =>
      guard(() async {
        final check = SurpriseCheck.fromServer(
          mapOf(await _api.post('/surprise/$checkId/verify', {'face': face})),
        );
        _changes.ping();
        return check;
      });

  @override
  Stream<SurpriseCheck?> watchSessionCheck(String sessionId) {
    late final StreamController<SurpriseCheck?> controller;
    Future<void> emit() async {
      try {
        final latest = await latestForSession(sessionId);
        if (!controller.isClosed && controller.hasListener) controller.add(latest);
      } on RepositoryException {
        // Mất mạng: giữ dữ liệu đang hiện, nối lại được thì sẽ hỏi lại.
      }
    }

    controller = StreamController<SurpriseCheck?>(
      onListen: () => _changes.addListener(emit),
      onCancel: () => _changes.removeListener(emit),
    );
    return controller.stream;
  }
}
