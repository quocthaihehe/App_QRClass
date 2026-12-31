import '../../Models/ApiResponse.dart';
import '../../Models/PaperInfoModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/TeachingLeaveModel.dart';
import '../../Repository/TeachingLeaveRepository.dart';
import '../../Utils/Changes.dart';

class TeachingLeaveService {
  TeachingLeaveRepository teachingLeaveRepository;

  TeachingLeaveService(this.teachingLeaveRepository);

  Changes get changes {
    return teachingLeaveRepository.changes;
  }

  Future<ApiResponse<List<TeachingLeaveModel>>> getLeaves() {
    return teachingLeaveRepository.getLeaves();
  }

  /// Server chưa có API lấy một đơn nên tìm trong danh sách đơn của mình
  Future<ApiResponse<TeachingLeaveModel>> getLeave(String id) async {
    ApiResponse<List<TeachingLeaveModel>> response = await getLeaves();
    if (!response.status) return response.failed();
    for (TeachingLeaveModel leave in response.data!) {
      if (leave.id == id) return ApiResponse(status: true, data: leave);
    }
    return ApiResponse(status: false, message: 'Không tìm thấy đơn này.');
  }

  /// Lấy lại số điện thoại, nơi làm đơn của đơn gần nhất để khỏi phải gõ lại
  Future<PaperInfoModel> getLastInfo() async {
    PaperInfoModel info = PaperInfoModel();
    ApiResponse<List<TeachingLeaveModel>> response = await getLeaves();
    if (response.status && response.data!.isNotEmpty) {
      info.phone = response.data!.first.phone;
      info.place = response.data!.first.place;
    }
    return info;
  }

  /// Kiểm tra trước khi gửi. Trả câu báo lỗi, hợp lệ thì trả chuỗi rỗng
  String checkForm(SessionModel? session, String reason, DateTime? makeupStart, String makeupRoom) {
    if (session == null) return 'Hãy chọn buổi dạy muốn xin nghỉ.';
    if (reason.trim().length < 5) return 'Lý do cần ít nhất 5 ký tự.';
    if (makeupStart == null) return 'Hãy chọn ngày và giờ dạy bù.';
    if (!makeupStart.isAfter(DateTime.now())) return 'Thời gian dạy bù phải ở sau hiện tại.';
    if (makeupRoom.trim() == '') return 'Hãy nhập phòng dạy bù.';
    return '';
  }

  Future<ApiResponse> createLeave(
    SessionModel session,
    String reason,
    DateTime makeupStart,
    String makeupRoom,
    PaperInfoModel info,
  ) {
    return teachingLeaveRepository.createLeave(
      session.id,
      reason.trim(),
      makeupStart,
      makeupRoom.trim(),
      info,
    );
  }

  Future<ApiResponse> deleteLeave(String id) {
    return teachingLeaveRepository.deleteLeave(id);
  }
}
