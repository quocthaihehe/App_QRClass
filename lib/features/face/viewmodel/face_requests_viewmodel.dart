import '../../../core/utils/base_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/face_repository.dart';

/// Dữ liệu của màn duyệt yêu cầu đổi khuôn mặt (giảng viên).
class FaceRequestsViewModel extends BaseViewModel {
  FaceRequestsViewModel(this._face) {
    load();
  }

  final FaceRepository _face;

  List<AppUser> students = []; // các sinh viên đang chờ duyệt
  bool loading = true;
  String? error;

  /// Tải danh sách yêu cầu.
  Future<void> load() async {
    try {
      students = await _face.changeRequests();
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Duyệt hoặc từ chối, sau đó tải lại danh sách dù thành công hay lỗi.
  Future<void> review(AppUser student, {required bool approved}) async {
    try {
      await _face.reviewChange(student.id, approved: approved);
    } finally {
      await load();
    }
  }
}
