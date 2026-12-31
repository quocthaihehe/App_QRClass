import 'dart:typed_data';

import '../../Models/ApiResponse.dart';
import '../../Models/LeaveModel.dart';
import '../../Models/PaperInfoModel.dart';
import '../../Models/SessionModel.dart';
import '../../Repository/LeaveRepository.dart';
import '../../Utils/Changes.dart';

class LeaveService {
  LeaveRepository leaveRepository;

  LeaveService(this.leaveRepository);

  Changes get changes {
    return leaveRepository.changes;
  }

  Future<ApiResponse<List<LeaveModel>>> getLeaves() {
    return leaveRepository.getLeaves();
  }

  /// Server chưa có API lấy một đơn nên tìm trong danh sách đơn của mình
  Future<ApiResponse<LeaveModel>> getLeave(String id) async {
    ApiResponse<List<LeaveModel>> response = await getLeaves();
    if (!response.status) return response.failed();
    for (LeaveModel leave in response.data!) {
      if (leave.id == id) return ApiResponse(status: true, data: leave);
    }
    return ApiResponse(status: false, message: 'Không tìm thấy đơn này.');
  }

  /// Lấy lại lớp, số điện thoại, nơi làm đơn của đơn gần nhất để khỏi phải gõ lại
  Future<PaperInfoModel> getLastInfo() async {
    PaperInfoModel info = PaperInfoModel();
    ApiResponse<List<LeaveModel>> response = await getLeaves();
    if (response.status && response.data!.isNotEmpty) {
      LeaveModel last = response.data!.first;
      info.className = last.className;
      info.phone = last.phone;
      info.place = last.place;
    }
    return info;
  }

  /// Kiểm tra trước khi gửi. Trả câu báo lỗi, hợp lệ thì trả chuỗi rỗng
  String checkForm(SessionModel? session, String reason) {
    if (session == null) return 'Hãy chọn buổi học muốn xin nghỉ.';
    if (reason.trim().length < 5) return 'Lý do cần ít nhất 5 ký tự.';
    return '';
  }

  Future<ApiResponse> createLeave(
    SessionModel session,
    String reason,
    List<String> images,
    PaperInfoModel info,
  ) {
    return leaveRepository.createLeave(session.id, reason.trim(), images, info);
  }

  Future<ApiResponse> approveLeave(String id) {
    return leaveRepository.approveLeave(id);
  }

  Future<ApiResponse> rejectLeave(String id, String note) {
    return leaveRepository.rejectLeave(id, note);
  }

  Future<ApiResponse> cancelLeave(String id) {
    return leaveRepository.cancelLeave(id);
  }

  Future<ApiResponse<Uint8List>> getImage(String path) {
    return leaveRepository.getImage(path);
  }
}
