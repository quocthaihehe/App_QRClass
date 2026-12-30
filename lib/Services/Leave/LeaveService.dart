import 'dart:typed_data';

import '../../Models/ApiResponse.dart';
import '../../Models/LeaveModel.dart';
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

  /// Kiểm tra trước khi gửi. Trả câu báo lỗi, hợp lệ thì trả chuỗi rỗng
  String checkForm(SessionModel? session, String reason) {
    if (session == null) return 'Hãy chọn buổi học muốn xin nghỉ.';
    if (reason.trim().length < 5) return 'Lý do cần ít nhất 5 ký tự.';
    return '';
  }

  Future<ApiResponse> createLeave(SessionModel session, String reason, List<String> images) {
    return leaveRepository.createLeave(session.id, reason.trim(), images);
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
