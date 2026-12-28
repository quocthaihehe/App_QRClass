import '../../../core/utils/base_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/face_repository.dart';
import '../../../data/repositories/schedule_repository.dart';

/// Các trạng thái: chờ quét, cần đăng ký khuôn mặt, đang xác minh, thành công, lỗi.
enum ScanPhase { idle, needFace, verifying, success, error }

/// Dữ liệu của màn điểm danh (sinh viên).
///
/// Thứ tự: quét QR -> máy chủ kiểm tra mã -> chụp khuôn mặt -> máy chủ so khuôn mặt -> có mặt.
class ScanViewModel extends BaseViewModel {
  ScanViewModel(this.user, this._schedule, this._attendance, this._face) {
    session = _schedule.ongoing(user);
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final FaceRepository _face;

  ScanPhase phase = ScanPhase.idle;
  String? error;
  ClassSession? session; // buổi học đang diễn ra
  AttendanceRecord? result; // kết quả khi điểm danh thành công

  /// Xử lý mã QR vừa quét.
  /// [captureFace] mở camera chụp khuôn mặt, trả về null nếu người dùng hủy.
  Future<void> checkIn(String qrToken, Future<List<double>?> Function() captureFace) async {
    session = _schedule.ongoing(user);
    final current = session;
    if (current == null) return _fail('Hiện không có lớp nào đang diễn ra.');
    // Mã QR có dạng QRC2|mã buổi học|..., phải đúng buổi đang học
    if (!qrToken.startsWith('QRC2|${current.id}|')) {
      return _fail('Mã QR không thuộc buổi học hiện tại.');
    }
    _setPhase(ScanPhase.verifying);
    try {
      // Chưa đăng ký khuôn mặt thì dừng lại và mời đăng ký
      if (!await _face.isRegistered()) return _setPhase(ScanPhase.needFace);
      // Kiểm tra mã trước, nên chụp khuôn mặt lâu cũng không làm mã hết hạn
      final ticket = await _attendance.scan(qrToken);
      final face = await captureFace();
      if (face == null) return _fail('Chưa chụp được khuôn mặt, hãy thử lại.');
      await _attendance.checkIn(ticket, face);
      result = AttendanceRecord(studentId: user.id, session: current, checkedAt: DateTime.now());
      _setPhase(ScanPhase.success);
    } on AppException catch (e) {
      _fail(e.message); // lỗi từ máy chủ, ví dụ "Khuôn mặt không khớp"
    }
  }

  /// Quay về trạng thái chờ quét.
  void reset() {
    result = null;
    session = _schedule.ongoing(user);
    _setPhase(ScanPhase.idle);
  }

  void _setPhase(ScanPhase next) {
    phase = next;
    error = null;
    notifyListeners();
  }

  void _fail(String message) {
    phase = ScanPhase.error;
    error = message;
    notifyListeners();
  }
}
