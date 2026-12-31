import 'dart:typed_data';

import '../Models/ApiResponse.dart';
import '../Models/LeaveModel.dart';
import '../Models/PaperInfoModel.dart';
import '../Utils/Changes.dart';
import '../Utils/Network/ApiClient.dart';
import '../Utils/Parameter.dart';

class LeaveRepository {
  ApiClient _apiClient;
  Changes changes = Changes();

  Map<String, Uint8List> _images = {};

  LeaveRepository(this._apiClient);

  Future<ApiResponse<List<LeaveModel>>> getLeaves() async {
    ApiResponse response = await _apiClient.get(Parameter.leaves);
    List<LeaveModel> leaves = [];
    if (response.status && response.data != null) {
      for (var item in response.data) {
        leaves.add(LeaveModel.fromJson(item));
      }
    }
    return response.withData(leaves);
  }

  /// [images] là nội dung ảnh dạng base64
  Future<ApiResponse> createLeave(
    String sessionId,
    String reason,
    List<String> images,
    PaperInfoModel info,
  ) async {
    ApiResponse response = await _apiClient.post(
      Parameter.leaves,
      body: {
        'sessionId': sessionId,
        'reason': reason,
        'images': images,
        'className': info.className,
        'phone': info.phone,
        'place': info.place,
      },
      timeout: Duration(seconds: 60),
    );
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse> approveLeave(String id) async {
    ApiResponse response = await _apiClient.post('${Parameter.leaves}/$id/approve');
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse> rejectLeave(String id, String note) async {
    ApiResponse response = await _apiClient.post(
      '${Parameter.leaves}/$id/reject',
      body: {'note': note},
    );
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse> cancelLeave(String id) async {
    ApiResponse response = await _apiClient.delete('${Parameter.leaves}/$id');
    if (response.status) changes.ping();
    return response;
  }

  Future<ApiResponse<Uint8List>> getImage(String path) async {
    if (_images[path] != null) {
      return ApiResponse(status: true, data: _images[path]);
    }
    ApiResponse response = await _apiClient.getImage(path);
    if (!response.status || response.data == null) return response.failed();

    if (_images.length >= 12) {
      _images.remove(_images.keys.first);
    }
    _images[path] = response.data;
    return response.withData(response.data);
  }

  void clear() {
    _images.clear();
  }
}
