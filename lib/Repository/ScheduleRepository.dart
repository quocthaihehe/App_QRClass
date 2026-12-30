import '../Models/ApiResponse.dart';
import '../Models/SessionModel.dart';
import '../Utils/Changes.dart';
import '../Utils/ErrorCodes.dart';
import '../Utils/Format.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

class SavedSessions {
  DateTime time = DateTime(2000);
  List<SessionModel> sessions = [];
}

/// Lịch học. Nhiều màn cùng đọc nên giữ kết quả 30 giây
class ScheduleRepository {
  ApiClient _apiClient;
  Changes changes = Changes();
  Map<String, SavedSessions> _saved = {};

  ScheduleRepository(this._apiClient);

  Future<ApiResponse<List<SessionModel>>> getSessions(DateTime from, DateTime to) async {
    Map<String, SavedSessions> saved = _saved;
    String key = '${dayParam(from)}_${dayParam(to)}';
    SavedSessions? old = saved[key];
    if (old != null && DateTime.now().difference(old.time).inSeconds < 30) {
      return ApiResponse(status: true, data: old.sessions);
    }

    ApiResponse response = await _apiClient.get(
      Parameter.sessions,
      query: {'from': dayParam(from), 'to': dayParam(to)},
    );
    // Mất mạng thì dùng lịch đã tải trước đó
    if (old != null && _isNetworkError(response)) {
      return ApiResponse(status: true, data: old.sessions);
    }

    List<SessionModel> sessions = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        sessions.add(SessionModel.fromJson(item));
      }
      sessions.sort((a, b) => a.start.compareTo(b.start));

      SavedSessions result = SavedSessions();
      result.time = DateTime.now();
      result.sessions = sessions;
      saved[key] = result;
    }
    return response.withData(sessions);
  }

  bool _isNetworkError(ApiResponse response) {
    return response.code == ErrorCodes.networkOffline || response.code == ErrorCodes.networkTimeout;
  }

  Future<ApiResponse<List<SessionModel>>> getSessionsOn(DateTime day) {
    return getSessions(day, day);
  }

  /// Buổi đang diễn ra, không có thì data là null
  Future<ApiResponse<SessionModel>> getOngoing(DateTime now) async {
    ApiResponse<List<SessionModel>> response = await getSessionsOn(now);
    if (!response.status) return response.failed();

    for (SessionModel session in response.data!) {
      if (session.isOngoing(now)) return ApiResponse(status: true, data: session);
    }
    return ApiResponse(status: true);
  }

  Future<ApiResponse<SessionModel>> getSession(String id) async {
    for (SavedSessions saved in _saved.values) {
      for (SessionModel session in saved.sessions) {
        if (session.id == id) return ApiResponse(status: true, data: session);
      }
    }
    ApiResponse response = await _apiClient.get('${Parameter.sessions}/$id');
    if (!response.status || response.data == null) return response.failed();
    return response.withData(SessionModel.fromJson(response.data));
  }

  /// Lịch trên server đã đổi: vẫn giữ bản cũ phòng khi mất mạng, nhưng lần sau phải tải lại
  void refresh() {
    for (SavedSessions saved in _saved.values) {
      saved.time = DateTime(2000);
    }
    changes.ping();
  }

  /// Đổi tài khoản thì bỏ hết. Tạo map mới để yêu cầu cũ về trễ không ghi nhầm vào
  void clear() {
    _saved = {};
  }
}
