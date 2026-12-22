import 'package:qrclass/core/utils/format.dart';
import 'package:qrclass/data/models/app_user.dart';
import 'package:qrclass/data/models/class_session.dart';

class MockAccount {
  const MockAccount(this.user, this.password);
  final AppUser user;
  final String password;
}

class _Slot {
  const _Slot(this.weekday, this.hour, this.minute, this.minutes, this.code, this.name,
      this.room, this.lecturerId);
  final int weekday;
  final int hour;
  final int minute;
  final int minutes;
  final String code;
  final String name;
  final String room;
  final String lecturerId;
}

/// Dữ liệu mẫu: tài khoản, danh sách lớp, thời khoá biểu theo tuần.
/// Thời khoá biểu được tính theo ngày nên lúc nào mở app cũng có dữ liệu "hôm nay".
class MockSeed {
  MockSeed._();

  static const String password = '123456';

  static const AppUser student = AppUser(
    id: 'sv1',
    name: 'Nguyễn Quốc Thái',
    email: 'sinhvien1@qrclass.app',
    code: '2280601234',
    role: UserRole.student,
    department: 'Khoa Công nghệ thông tin',
  );

  static const AppUser lecturer = AppUser(
    id: 'gv1',
    name: 'Nguyễn Văn An',
    email: 'nguyenchitoan@qrclass.app',
    code: 'GV0123',
    role: UserRole.lecturer,
    department: 'Khoa Công nghệ thông tin',
  );

  static const List<AppUser> classmates = [
    AppUser(id: 'sv2', name: 'Trần Minh Anh', email: 'sv2@qrclass.app', code: '2280601301', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv3', name: 'Lê Hoàng Phúc', email: 'sv3@qrclass.app', code: '2280601302', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv4', name: 'Phạm Gia Hân', email: 'sv4@qrclass.app', code: '2280601303', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv5', name: 'Võ Thanh Tùng', email: 'sv5@qrclass.app', code: '2280601304', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv6', name: 'Đặng Khánh Linh', email: 'sv6@qrclass.app', code: '2280601305', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv7', name: 'Bùi Anh Khoa', email: 'sv7@qrclass.app', code: '2280601306', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv8', name: 'Ngô Thùy Dương', email: 'sv8@qrclass.app', code: '2280601307', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv9', name: 'Huỳnh Đức Trí', email: 'sv9@qrclass.app', code: '2280601308', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv10', name: 'Phan Bảo Ngọc', email: 'sv10@qrclass.app', code: '2280601309', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv11', name: 'Đỗ Minh Quân', email: 'sv11@qrclass.app', code: '2280601310', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
    AppUser(id: 'sv12', name: 'Lý Tuấn Kiệt', email: 'sv12@qrclass.app', code: '2280601311', role: UserRole.student, department: 'Khoa Công nghệ thông tin'),
  ];

  static const List<MockAccount> accounts = [
    MockAccount(student, password),
    MockAccount(lecturer, password),
  ];

  static List<AppUser> get roster => [student, ...classmates];

  static AppUser? userById(String id) {
    if (id == lecturer.id) return lecturer;
    for (final u in roster) {
      if (u.id == id) return u;
    }
    return null;
  }

  static const Map<String, String> _lecturerNames = {
    'gv1': 'Nguyễn Văn An',
    'gv2': 'Trần Minh Khoa',
    'gv3': 'Lê Thu Hà',
  };

  static const List<_Slot> _slots = [
    _Slot(1, 7, 0, 150, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', 'gv1'),
    _Slot(1, 12, 30, 120, 'SEC305', 'An toàn ứng dụng web', 'B1-02.01', 'gv1'),
    _Slot(2, 9, 30, 120, 'NET302', 'Lập trình mạng máy tính', 'A2-04.07', 'gv1'),
    _Slot(3, 7, 0, 150, 'DBS301', 'Cơ sở dữ liệu nâng cao', 'C1-01.02', 'gv2'),
    _Slot(3, 14, 0, 120, 'ENG204', 'Tiếng Anh chuyên ngành', 'D3-06.01', 'gv3'),
    _Slot(4, 12, 30, 150, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', 'gv1'),
    _Slot(5, 7, 0, 120, 'NET302', 'Lập trình mạng máy tính', 'A2-04.07', 'gv1'),
    _Slot(5, 9, 30, 120, 'SEC305', 'An toàn ứng dụng web', 'B1-02.01', 'gv1'),
    _Slot(6, 7, 0, 150, 'DBS301', 'Cơ sở dữ liệu nâng cao', 'C1-01.02', 'gv2'),
  ];

  static const _Slot _demo =
      _Slot(0, 0, 0, 90, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', 'gv1');

  static ClassSession _make(DateTime day, int hour, int minute, int minutes, _Slot s) {
    final start = DateTime(day.year, day.month, day.day, hour, minute);
    return ClassSession(
      id: '${s.code}-${dayKey(day)}-${two(hour)}${two(minute)}',
      courseCode: s.code,
      courseName: s.name,
      room: s.room,
      lecturerId: s.lecturerId,
      lecturerName: _lecturerNames[s.lecturerId] ?? '',
      start: start,
      end: start.add(Duration(minutes: minutes)),
    );
  }

  /// Các buổi học trong [day]. Riêng ngày hôm nay, nếu không có buổi nào đang diễn ra
  /// thì thêm một buổi thực hành bắt đầu từ đầu giờ hiện tại để luôn có cái để thử.
  static List<ClassSession> forDay(DateTime day, DateTime now) {
    final d = dateOnly(day);
    final out = <ClassSession>[];
    for (final s in _slots) {
      if (s.weekday == d.weekday) out.add(_make(d, s.hour, s.minute, s.minutes, s));
    }
    if (sameDay(d, now) && !out.any((x) => x.isOngoing(now))) {
      out.add(_make(d, now.hour, 0, 90, _demo));
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  /// Dựng lại buổi học từ id dạng MÃMÔN-yyyyMMdd-HHmm.
  static ClassSession? fromId(String id) {
    final parts = id.split('-');
    if (parts.length != 3 || parts[1].length != 8 || parts[2].length != 4) return null;
    final y = int.tryParse(parts[1].substring(0, 4));
    final m = int.tryParse(parts[1].substring(4, 6));
    final d = int.tryParse(parts[1].substring(6, 8));
    final hh = int.tryParse(parts[2].substring(0, 2));
    final mm = int.tryParse(parts[2].substring(2, 4));
    if (y == null || m == null || d == null || hh == null || mm == null) return null;
    final day = DateTime(y, m, d);
    for (final s in _slots) {
      if (s.weekday == day.weekday && s.hour == hh && s.minute == mm && s.code == parts[0]) {
        return _make(day, hh, mm, s.minutes, s);
      }
    }
    return _make(day, hh, mm, 90, _demo);
  }
}
