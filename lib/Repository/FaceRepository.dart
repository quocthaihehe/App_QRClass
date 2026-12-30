import '../Models/ApiResponse.dart';
import '../Models/ChangeRequestModel.dart';
import '../Models/FaceStatusModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

/// Khuôn mặt gửi lên server là dãy 256 số, không phải ảnh
class FaceRepository {
  ApiClient _apiClient;
  Changes changes = Changes();

  FaceRepository(this._apiClient);

  Future<ApiResponse<FaceStatusModel>> getStatus() async {
    ApiResponse response = await _apiClient.get(Parameter.myFace);
    if (!response.status || response.data == null) return response.failed();
    return response.withData(FaceStatusModel.fromJson(response.data));
  }

  Future<ApiResponse<FaceStatusModel>> register(List<double> face) async {
    ApiResponse response = await _apiClient.post(Parameter.myFace, body: {'face': face});
    if (!response.status || response.data == null) return response.failed();
    changes.ping();
    return response.withData(FaceStatusModel.fromJson(response.data));
  }

  Future<ApiResponse<List<ChangeRequestModel>>> getFaceChanges() async {
    ApiResponse response = await _apiClient.get(Parameter.faceChanges);
    List<ChangeRequestModel> requests = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        requests.add(ChangeRequestModel.fromJson(ChangeKind.face, item));
      }
    }
    return response.withData(requests);
  }

  Future<ApiResponse> approveFaceChange(String id) async {
    ApiResponse response = await _apiClient.post('${Parameter.faceChanges}/$id/approve');
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse> rejectFaceChange(String id) async {
    ApiResponse response = await _apiClient.post('${Parameter.faceChanges}/$id/reject');
    if (response.status) changes.ping();
    return response;
  }
}
