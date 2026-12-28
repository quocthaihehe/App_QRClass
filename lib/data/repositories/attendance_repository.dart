import '../data_notifier.dart';
import '../mock/mock_seed.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../remote/demo_api.dart';

/// Mọi việc về điểm danh. Dữ liệu nằm trên máy chủ.
class AttendanceRepository {
  AttendanceRepository(this._notifier);

  final DataNotifier _notifier; // báo cho các màn hình khi dữ liệu đổi
  final _api = DemoApi.instance;

  /// Danh sách sinh viên của lớp.
  List<AppUser> get roster => MockSeed.roster;

  // ---------- Giảng viên ----------

  /// Buổi học có đang mở điểm danh không.
  Future<bool> isOpen(String sessionId) async {
    final data = await _api.request('GET', '/sessions/$sessionId/state');
    return data['open'];
  }

  /// Mở hoặc đóng điểm danh.
  Future<void> setOpen(ClassSession session, bool open) async {
    await _api.request('POST', '/sessions/open', {
      'sessionId': session.id,
      'open': open,
      ...session.toServer(), // dấu ... là chép thêm tên môn và giờ học vào
    });
    _notifier.changed();
  }

  /// Lấy nội dung mã QR của phút hiện tại.
  Future<String> qrToken(String sessionId) async {
    final data = await _api.request('GET', '/sessions/$sessionId/qr');
    return data['token'];
  }

  /// Danh sách đã có mặt của một buổi học.
  Future<List<AttendanceRecord>> forSession(String sessionId) async {
    final rows = await _api.request('GET', '/sessions/$sessionId/attendance');
    return _toRecords(rows);
  }

  /// Điểm danh tay: thêm (present = true) hoặc bỏ (present = false) một sinh viên.
  /// [simulated] là true khi bấm nút giả lập để chạy thử.
  Future<void> mark(ClassSession session, AppUser student,
      {required bool present, bool simulated = false}) async {
    await _api.request('POST', '/sessions/${session.id}/attendance', {
      'studentId': student.id,
      'present': present,
      'simulated': simulated,
      ...session.toServer(),
    });
    _notifier.changed();
  }

  // ---------- Sinh viên ----------

  /// Bước 1: gửi mã QR vừa quét. Mã đúng thì nhận được một "lượt quét" dùng trong 3 phút.
  Future<String> scan(String qrToken) async {
    final data = await _api.request('POST', '/attendance/scan', {'token': qrToken});
    return data['ticket'];
  }

  /// Bước 2: gửi lượt quét kèm khuôn mặt vừa chụp để hoàn tất điểm danh.
  Future<void> checkIn(String ticket, List<double> face) async {
    await _api.request('POST', '/attendance', {'ticket': ticket, 'embedding': face});
    _notifier.changed();
  }

  /// Lịch sử điểm danh của sinh viên đang đăng nhập, mới nhất đứng trước.
  Future<List<AttendanceRecord>> history(AppUser student) async {
    final rows = await _api.request('GET', '/attendance');
    final records = _toRecords(rows);
    // Riêng sinh viên mẫu có thêm lịch sử cũ để màn hình không bị trống
    if (student.id == MockSeed.student.id) {
      final saved = {for (final record in records) record.session.id}; // buổi đã có trên máy chủ
      records.addAll(MockSeed.sampleHistory().where((r) => !saved.contains(r.session.id)));
    }
    records.sort((a, b) => b.session.start.compareTo(a.session.start));
    return records;
  }

  /// Đổi dữ liệu JSON của máy chủ thành danh sách AttendanceRecord.
  List<AttendanceRecord> _toRecords(List rows) {
    final records = <AttendanceRecord>[];
    for (final row in rows) {
      final session = MockSeed.fromId(row['sessionId']);
      if (session == null) continue; // mã buổi học lạ thì bỏ qua
      records.add(AttendanceRecord(
        studentId: row['studentId'],
        session: session,
        checkedAt: DateTime.parse(row['checkedAt']).toLocal(), // đổi sang giờ điện thoại
      ));
    }
    return records;
  }
}
