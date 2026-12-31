import '../Models/ApiResponse.dart';
import '../Models/PaperInfoModel.dart';
import '../Models/TeachingLeaveModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

class TeachingLeaveRepository {
  ApiClient _apiClient;
  Changes changes = Changes();

  TeachingLeaveRepository(this._apiClient);

  Future<ApiResponse<List<TeachingLeaveModel>>> getLeaves() async {
    ApiResponse response = await _apiClient.get(Parameter.teachingLeaves);
    List<TeachingLeaveModel> leaves = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        leaves.add(TeachingLeaveModel.fromJson(item));
      }
    }
    return response.withData(leaves);
  }

  Future<ApiResponse> createLeave(
    String sessionId,
    String reason,
    DateTime makeupStart,
    String makeupRoom,
    PaperInfoModel info,
  ) async {
    ApiResponse response = await _apiClient.post(
      Parameter.teachingLeaves,
      body: {
        'sessionId': sessionId,
        'reason': reason,
        'makeupStart': makeupStart.toUtc().toIso8601String(),
        'makeupRoom': makeupRoom,
        'phone': info.phone,
        'place': info.place,
      },
    );
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse> deleteLeave(String id) async {
    ApiResponse response = await _apiClient.delete('${Parameter.teachingLeaves}/$id');
    if (response.status) changes.ping();
    return response;
  }
}
