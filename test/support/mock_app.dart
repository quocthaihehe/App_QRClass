import 'package:flutter/widgets.dart';
import 'package:qrclass/core/config/app_config.dart';
import 'package:qrclass/core/network/network_status.dart';
import 'package:qrclass/data/app_repositories.dart';
import 'package:qrclass/features/face/face_capture.dart';

import 'mock_database.dart';
import 'mock_repositories.dart';

/// Toàn bộ dữ liệu giả, để test giao diện không cần server.
AppRepositories mockRepositories(MockDatabase db) => AppRepositories(
      config: const AppConfig(apiBaseUrl: 'http://test'),
      network: NetworkStatus.alwaysOnline(),
      auth: MockAuthRepository(db),
      schedule: MockScheduleRepository(db),
      attendance: MockAttendanceRepository(db),
      surpriseChecks: MockSurpriseCheckRepository(db),
      leave: MockLeaveRepository(db),
      face: MockFaceRepository(db),
      faceCapture: const MockFaceCapture(),
    );

/// Không mở camera.
class MockFaceCapture implements FaceCapture {
  const MockFaceCapture();

  @override
  Future<List<double>?> capture(BuildContext context, {bool register = false, Duration? limit}) async =>
      List<double>.filled(256, 1 / 16);
}
