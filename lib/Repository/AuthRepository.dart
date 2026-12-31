import '../Models/ApiResponse.dart';
import '../Models/ChangeRequestModel.dart';
import '../Models/UserModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Network/TokenStore.dart';
import '../Utils/Parameter.dart';

class AuthRepository {
  ApiClient _apiClient;
  TokenStore _tokens;
  Changes changes = Changes();

  AuthRepository(this._apiClient, this._tokens);

  UserModel? get currentUser {
    if (_tokens.token == null || _tokens.userJson == null) return null;
    return UserModel.fromJson(_tokens.userJson!);
  }

  Future<ApiResponse<UserModel>> login(String email, String password) async {
    ApiResponse response = await _apiClient.post(Parameter.login, body: {
      'email': email.trim(),
      'password': password,
      'deviceId': _tokens.deviceId,
    });
    if (!response.status || response.data == null) return response.failed();

    await _tokens.saveSession(response.data['accessToken'], response.data['user']);
    changes.ping();
    return response.withData(UserModel.fromJson(response.data['user']));
  }

  Future<void> logout() async {
    await _tokens.clearSession();
    changes.ping();
  }

  Future<ApiResponse> requestDeviceChange(String email, String password) {
    return _apiClient.post(Parameter.requestDeviceChange, body: {
      'email': email.trim(),
      'password': password,
      'deviceId': _tokens.deviceId,
    });
  }

  Future<ApiResponse<List<ChangeRequestModel>>> getDeviceChanges() async {
    ApiResponse response = await _apiClient.get(Parameter.deviceChanges);
    List<ChangeRequestModel> requests = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        requests.add(ChangeRequestModel.fromJson(ChangeKind.device, item));
      }
    }
    return response.withData(requests);
  }

  Future<ApiResponse> approveDeviceChange(String id) {
    return _apiClient.post('${Parameter.deviceChanges}/$id/approve');
  }

  Future<ApiResponse> rejectDeviceChange(String id) {
    return _apiClient.post('${Parameter.deviceChanges}/$id/reject');
  }
}
