import 'dart:async';

import 'package:flutter/foundation.dart';

import '../Models/ApiResponse.dart';
import '../Models/AttendanceModel.dart';
import '../Models/CheckInPassModel.dart';
import '../Models/QrTicketModel.dart';
import '../Models/SessionCountModel.dart';
import '../Models/UserModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Network/RealtimeClient.dart';
import '../Utils/Parameter.dart';

class AttendanceRepository {
  ApiClient _apiClient;
  RealtimeClient _realtime;
  Changes changes = Changes();

  Map<String, bool> _open = {};
  StreamSubscription? _subscription;

  AttendanceRepository(this._apiClient, this._realtime) {
    _subscription = _realtime.sessionState.listen((event) {
      _open[event.$1] = event.$2;
      changes.ping();
    });
  }

  ValueListenable<bool> get liveConnected {
    return _realtime.online;
  }

  Future<ApiResponse<List<UserModel>>> getRoster(String sessionId) async {
    ApiResponse response = await _apiClient.get('${Parameter.sessions}/$sessionId/roster');
    List<UserModel> students = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        students.add(UserModel.fromJson(item));
      }
    }
    return response.withData(students);
  }

  Future<ApiResponse<Map<String, SessionCountModel>>> getCounts(List<String> sessionIds) async {
    Map<String, SessionCountModel> counts = {};
    if (sessionIds.isEmpty) return ApiResponse(status: true, data: counts);

    ApiResponse response = await _apiClient.get(
      Parameter.counts,
      query: {'ids': sessionIds.join(',')},
    );
    if (response.status && response.data != null) {
      for (var item in response.data) {
        SessionCountModel count = SessionCountModel.fromJson(item);
        counts[count.sessionId] = count;
      }
    }
    return response.withData(counts);
  }

  Future<ApiResponse<bool>> getIsOpen(String sessionId) async {
    ApiResponse response = await _apiClient.get('${Parameter.sessions}/$sessionId/state');
    if (response.status && response.data != null) {
      bool isOpen = response.data['isOpen'];
      _open[sessionId] = isOpen;
      return response.withData(isOpen);
    }
    // Không hỏi được server thì dùng trạng thái đã biết
    if (_open[sessionId] != null) {
      return ApiResponse(status: true, data: _open[sessionId]);
    }
    return response.failed();
  }

  Future<ApiResponse> openSession(String sessionId) async {
    ApiResponse response = await _apiClient.post('${Parameter.sessions}/$sessionId/open');
    _saveOpen(sessionId, true, response);
    return response;
  }

  Future<ApiResponse> closeSession(String sessionId) async {
    ApiResponse response = await _apiClient.post('${Parameter.sessions}/$sessionId/close');
    _saveOpen(sessionId, false, response);
    return response;
  }

  void _saveOpen(String sessionId, bool isOpen, ApiResponse response) {
    if (!response.status) return;
    _open[sessionId] = isOpen;
    changes.ping();
  }

  Future<ApiResponse<QrTicketModel>> getQr(String sessionId) async {
    ApiResponse response = await _apiClient.get('${Parameter.sessions}/$sessionId/qr');
    if (!response.status || response.data == null) return response.failed();
    return response.withData(QrTicketModel.fromJson(response.data));
  }

  Future<ApiResponse> pairDisplay(String sessionId, String code) {
    return _apiClient.post('${Parameter.sessions}/$sessionId/displays', body: {'code': code});
  }

  /// Bước 1: gửi mã QR vừa quét
  Future<ApiResponse<CheckInPassModel>> scan(String token) async {
    ApiResponse response = await _apiClient.post(Parameter.scan, body: {'token': token});
    if (!response.status || response.data == null) return response.failed();
    return response.withData(CheckInPassModel.fromJson(response.data));
  }

  /// Bước 2: gửi khuôn mặt, khớp thì server ghi nhận điểm danh
  Future<ApiResponse<AttendanceModel>> checkIn(String ticket, List<double> face) async {
    ApiResponse response = await _apiClient.post(
      Parameter.checkIn,
      body: {'ticket': ticket, 'face': face},
    );
    if (!response.status || response.data == null) return response.failed();
    changes.ping();
    return response.withData(AttendanceModel.fromJson(response.data));
  }

  Future<ApiResponse<List<AttendanceModel>>> getMyAttendance() async {
    return _readRecords(await _apiClient.get(Parameter.myAttendance));
  }

  Future<ApiResponse<List<AttendanceModel>>> getAttendance(String sessionId) async {
    return _readRecords(await _apiClient.get('${Parameter.sessions}/$sessionId/attendance'));
  }

  ApiResponse<List<AttendanceModel>> _readRecords(ApiResponse response) {
    List<AttendanceModel> records = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        records.add(AttendanceModel.fromJson(item));
      }
    }
    return response.withData(records);
  }

  /// Bảng điểm danh trực tiếp. Màn khác được báo tối đa 2 giây một lần để không gọi server quá nhiều
  Stream<List<AttendanceModel>> watchSession(String sessionId) {
    return _realtime.watch(sessionId).map((records) {
      scheduleMicrotask(() => changes.pingThrottled(Duration(seconds: 2)));
      return records;
    });
  }

  Future<ApiResponse<AttendanceModel>> markManual(
    String sessionId,
    String studentId,
    AttendanceStatus status,
  ) async {
    ApiResponse response = await _apiClient.put(
      '${Parameter.sessions}/$sessionId/attendance/$studentId',
      body: {'status': status.name},
    );
    if (!response.status || response.data == null) return response.failed();
    changes.ping();
    return response.withData(AttendanceModel.fromJson(response.data));
  }

  void clear() {
    _open.clear();
  }

  void dispose() {
    _subscription?.cancel();
    changes.dispose();
  }
}
