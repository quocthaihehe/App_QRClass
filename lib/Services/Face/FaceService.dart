import '../../Models/ApiResponse.dart';
import '../../Models/FaceStatusModel.dart';
import '../../Repository/FaceRepository.dart';
import '../../Utils/Changes.dart';

class FaceService {
  FaceRepository faceRepository;

  FaceService(this.faceRepository);

  Changes get changes {
    return faceRepository.changes;
  }

  Future<ApiResponse<FaceStatusModel>> getStatus() {
    return faceRepository.getStatus();
  }

  Future<ApiResponse<FaceStatusModel>> register(List<double> face) {
    return faceRepository.register(face);
  }
}
