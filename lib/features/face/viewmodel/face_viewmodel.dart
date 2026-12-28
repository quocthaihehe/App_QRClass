import '../../../core/utils/base_view_model.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/face_repository.dart';

/// Các trạng thái của màn khuôn mặt: đang tải, chưa đăng ký, đang lưu, đã đăng ký.
enum FacePhase { loading, notRegistered, capturing, registered }

/// Dữ liệu của màn đăng ký khuôn mặt (sinh viên).
class FaceViewModel extends BaseViewModel {
  FaceViewModel(this._face) {
    load(); // mở màn hình là tải trạng thái ngay
  }

  final FaceRepository _face;

  FacePhase phase = FacePhase.loading;
  bool changeRequested = false; // đã xin đổi khuôn mặt, đang chờ duyệt
  String? error;

  /// Hỏi máy chủ xem đã đăng ký khuôn mặt chưa.
  Future<void> load() async {
    try {
      final registered = await _face.isRegistered();
      changeRequested = await _face.isChangeRequested();
      phase = registered ? FacePhase.registered : FacePhase.notRegistered;
    } on AppException catch (e) {
      error = e.message;
    }
    notifyListeners();
  }

  /// Gửi khuôn mặt vừa chụp lên máy chủ.
  Future<void> register(List<double> face) async {
    phase = FacePhase.capturing; // hiện trạng thái đang lưu
    error = null;
    notifyListeners();
    try {
      await _face.register(face);
      phase = FacePhase.registered;
    } on AppException catch (e) {
      phase = FacePhase.notRegistered; // chưa lưu được, cho chụp lại
      error = e.message;
    }
    notifyListeners();
  }

  /// Gửi yêu cầu đổi khuôn mặt cho giảng viên.
  Future<void> requestChange() async {
    try {
      await _face.requestChange();
      changeRequested = true;
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    notifyListeners();
  }
}
