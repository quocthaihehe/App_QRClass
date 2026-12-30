import '../Models/ApiResponse.dart';
import '../Models/SurpriseCheckModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

class SurpriseRepository {
  ApiClient _apiClient;
  Changes changes = Changes();

  SurpriseRepository(this._apiClient);

  Future<ApiResponse<SurpriseCheckModel>> createCheck(String sessionId) async {
    ApiResponse response = await _apiClient.post('${Parameter.sessions}/$sessionId/surprise');
    if (!response.status || response.data == null) return response.failed();
    changes.ping();
    return response.withData(SurpriseCheckModel.fromJson(response.data));
  }

  Future<ApiResponse<SurpriseCheckModel>> getCheck(String id) async {
    ApiResponse response = await _apiClient.get('${Parameter.surprise}/$id');
    if (!response.status || response.data == null) return response.failed();
    return response.withData(SurpriseCheckModel.fromJson(response.data));
  }

  Future<ApiResponse<List<SurpriseCheckModel>>> getMyChecks() async {
    return _readChecks(await _apiClient.get(Parameter.surprise));
  }

  Future<ApiResponse<List<SurpriseCheckModel>>> getSessionChecks(String sessionId) async {
    return _readChecks(await _apiClient.get('${Parameter.sessions}/$sessionId/surprise'));
  }

  ApiResponse<List<SurpriseCheckModel>> _readChecks(ApiResponse response) {
    List<SurpriseCheckModel> checks = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        checks.add(SurpriseCheckModel.fromJson(item));
      }
    }
    return response.withData(checks);
  }

  Future<ApiResponse<SurpriseCheckModel>> verify(String checkId, List<double> face) async {
    ApiResponse response = await _apiClient.post(
      '${Parameter.surprise}/$checkId/verify',
      body: {'face': face},
    );
    if (!response.status || response.data == null) return response.failed();
    changes.ping();
    return response.withData(SurpriseCheckModel.fromJson(response.data));
  }
}
