import '../../../core/utils/base_view_model.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/face_repository.dart';

/// Dữ liệu của màn Hồ sơ.
class ProfileViewModel extends BaseViewModel {
  ProfileViewModel(this.user, this._face, this._notifier) {
    _notifier.addListener(load);
    load();
  }

  final AppUser user;
  final FaceRepository _face;
  final DataNotifier _notifier;

  bool faceRegistered = false; // sinh viên: đã đăng ký khuôn mặt chưa
  int faceRequests = 0; // giảng viên: số yêu cầu đổi khuôn mặt đang chờ

  Future<void> load() async {
    try {
      if (user.isStudent) {
        faceRegistered = await _face.isRegistered();
      } else {
        final students = await _face.changeRequests();
        faceRequests = students.length;
      }
    } on AppException {
      // Mất kết nối: giữ thông tin cũ, các mục khác của Hồ sơ vẫn dùng được
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _notifier.removeListener(load);
    super.dispose();
  }
}
