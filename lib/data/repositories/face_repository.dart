import '../data_notifier.dart';
import '../mock/mock_seed.dart';
import '../models/app_user.dart';
import '../remote/demo_api.dart';

/// Đăng ký khuôn mặt và yêu cầu đổi khuôn mặt.
class FaceRepository {
  FaceRepository(this._notifier);

  final DataNotifier _notifier;
  final _api = DemoApi.instance;

  // ---------- Sinh viên ----------

  /// Đã đăng ký khuôn mặt chưa.
  Future<bool> isRegistered() async {
    final data = await _api.request('GET', '/faces/me');
    return data['registered'];
  }

  /// Có đang chờ giảng viên cho đổi khuôn mặt không.
  Future<bool> isChangeRequested() async {
    final data = await _api.request('GET', '/faces/me');
    return data['changeRequested'];
  }

  /// Đăng ký khuôn mặt. [face] là 256 số đặc trưng, không phải ảnh.
  Future<void> register(List<double> face) async {
    await _api.request('PUT', '/faces/me', {'embedding': face});
    _notifier.changed();
  }

  /// Xin đổi khuôn mặt. Khuôn mặt cũ vẫn dùng được đến khi giảng viên đồng ý.
  Future<void> requestChange() async {
    await _api.request('POST', '/faces/me/change-request');
    _notifier.changed();
  }

  // ---------- Giảng viên ----------

  /// Những sinh viên đang xin đổi khuôn mặt.
  Future<List<AppUser>> changeRequests() async {
    final rows = await _api.request('GET', '/faces/change-requests');
    final students = <AppUser>[];
    for (final row in rows) {
      final student = MockSeed.userById(row['studentId']); // tìm tên, mã số theo id
      if (student != null) students.add(student);
    }
    return students;
  }

  /// Đồng ý (approved = true) hoặc từ chối cho đổi khuôn mặt.
  Future<void> reviewChange(String studentId, {required bool approved}) async {
    await _api.request('POST', '/faces/change-requests/review', {
      'studentId': studentId,
      'approved': approved,
    });
    _notifier.changed();
  }
}
