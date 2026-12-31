import '../../Models/ApiResponse.dart';
import '../../Models/ChangeRequestModel.dart';
import '../../Repository/AuthRepository.dart';
import '../../Repository/FaceRepository.dart';

class DeviceChangesService {
  AuthRepository authRepository;
  FaceRepository faceRepository;

  DeviceChangesService(this.authRepository, this.faceRepository);

  Future<ApiResponse<List<ChangeRequestModel>>> getRequests() async {
    var (response, response1) = await (
      authRepository.getDeviceChanges(),
      faceRepository.getFaceChanges(),
    ).wait;
    if (!response.status) return response.failed();
    if (!response1.status) return response1.failed();

    List<ChangeRequestModel> requests = [];
    requests.addAll(response.data!);
    requests.addAll(response1.data!);
    requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return ApiResponse(status: true, data: requests);
  }

  Future<ApiResponse> approve(ChangeRequestModel request) {
    if (request.kind == ChangeKind.device) {
      return authRepository.approveDeviceChange(request.id);
    }
    return faceRepository.approveFaceChange(request.id);
  }

  Future<ApiResponse> reject(ChangeRequestModel request) {
    if (request.kind == ChangeKind.device) {
      return authRepository.rejectDeviceChange(request.id);
    }
    return faceRepository.rejectFaceChange(request.id);
  }
}
