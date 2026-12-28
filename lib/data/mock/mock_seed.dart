import '../../core/utils/format.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';

/// Một dòng của thời khóa biểu, lặp lại mỗi tuần.
class _Slot {
  const _Slot(this.weekday, this.hour, this.minute, this.minutes, this.code, this.name,
      this.room, this.lecturer);

  final int weekday; // thứ trong tuần: 1 là thứ hai, 7 là chủ nhật
  final int hour; // giờ bắt đầu
  final int minute; // phút bắt đầu
  final int minutes; // học trong bao nhiêu phút
  final String code; // mã môn
  final String name; // tên môn
  final String room; // phòng
  final AppUser lecturer; // giảng viên
}

/// Dữ liệu mẫu có sẵn trong app: người dùng, thời khóa biểu và lịch sử cũ.
/// Danh sách người dùng phải khớp với Database.java ở máy chủ.
class MockSeed {
  MockSeed._(); // chỉ có hàm static nên không cho tạo đối tượng

  /// Mật khẩu chung của các tài khoản mẫu.
  static const password = '123456';

  // ---------- Người dùng ----------

  static const student = AppUser(
    id: 'sv1',
    name: 'Nguyễn Quốc Thái',
    email: 'sv@qrclass.app',
    code: '2280601234',
    role: UserRole.student,
  );

  static const lecturer = AppUser(
    id: 'gv1',
    name: 'Nguyễn Văn An',
    email: 'gv@qrclass.app',
    code: 'GV0123',
    role: UserRole.lecturer,
  );
  static const lecturer2 = AppUser(
    id: 'gv2',
    name: 'Trần Minh Khoa',
    email: 'gv2@qrclass.app',
    code: 'GV0124',
    role: UserRole.lecturer,
  );
  static const lecturer3 = AppUser(
    id: 'gv3',
    name: 'Lê Thu Hà',
    email: 'gv3@qrclass.app',
    code: 'GV0125',
    role: UserRole.lecturer,
  );

  static const lecturers = [lecturer, lecturer2, lecturer3];

  static const _classmateNames = [
    'Trần Minh Anh', 'Lê Hoàng Phúc', 'Phạm Gia Hân', 'Võ Thanh Tùng', //
    'Đặng Khánh Linh', 'Bùi Anh Khoa', 'Ngô Thùy Dương', 'Huỳnh Đức Trí',
    'Phan Bảo Ngọc', 'Đỗ Minh Quân', 'Lý Tuấn Kiệt',
  ];

  /// Danh sách lớp: sinh viên mẫu và các bạn sv2, sv3, ..., sv12.
  static final List<AppUser> roster = [
    student,
    for (var i = 0; i < _classmateNames.length; i++)
      AppUser(
        id: 'sv${i + 2}',
        name: _classmateNames[i],
        email: 'sv${i + 2}@qrclass.app',
        code: '${2280601301 + i}',
        role: UserRole.student,
      ),
  ];

  /// Tìm người dùng theo id. Không có thì trả về null.
  static AppUser? userById(String id) {
    for (final user in [...lecturers, ...roster]) {
      if (user.id == id) return user;
    }
    return null;
  }

  // ---------- Thời khóa biểu ----------

  static const _slots = [
    _Slot(1, 7, 0, 150, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', lecturer),
    _Slot(1, 12, 30, 120, 'SEC305', 'An toàn ứng dụng web', 'B1-02.01', lecturer),
    _Slot(2, 9, 30, 120, 'NET302', 'Lập trình mạng máy tính', 'A2-04.07', lecturer),
    _Slot(3, 7, 0, 150, 'DBS301', 'Cơ sở dữ liệu nâng cao', 'C1-01.02', lecturer2),
    _Slot(3, 14, 0, 120, 'ENG204', 'Tiếng Anh chuyên ngành', 'D3-06.01', lecturer3),
    _Slot(4, 12, 30, 150, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', lecturer),
    _Slot(5, 7, 0, 120, 'NET302', 'Lập trình mạng máy tính', 'A2-04.07', lecturer),
    _Slot(5, 9, 30, 120, 'SEC305', 'An toàn ứng dụng web', 'B1-02.01', lecturer),
    _Slot(6, 7, 0, 150, 'DBS301', 'Cơ sở dữ liệu nâng cao', 'C1-01.02', lecturer2),
  ];

  /// Buổi thực hành thêm vào hôm nay khi không có lớp nào, để lúc nào cũng thử điểm danh được.
  static const _demo =
      _Slot(0, 0, 0, 90, 'MOB301', 'Lập trình thiết bị di động', 'A2-05.03', lecturer);

  /// Tạo buổi học từ một dòng thời khóa biểu, vào ngày và giờ cho trước.
  static ClassSession _makeSession(_Slot slot, DateTime start) {
    return ClassSession(
      id: '${slot.code}-${dayKey(start)}-${two(start.hour)}${two(start.minute)}',
      courseCode: slot.code,
      courseName: slot.name,
      room: slot.room,
      lecturerId: slot.lecturer.id,
      lecturerName: slot.lecturer.name,
      start: start,
      end: start.add(Duration(minutes: slot.minutes)),
    );
  }

  /// Các buổi học trong ngày [day], xếp theo giờ.
  static List<ClassSession> forDay(DateTime day, DateTime now) {
    final sessions = <ClassSession>[];
    for (final slot in _slots) {
      if (slot.weekday != day.weekday) continue; // không đúng thứ thì bỏ qua
      final start = DateTime(day.year, day.month, day.day, slot.hour, slot.minute);
      sessions.add(_makeSession(slot, start));
    }
    // Hôm nay mà không có lớp nào đang diễn ra thì thêm buổi thực hành, bắt đầu từ đầu giờ này
    final hasOngoing = sessions.any((s) => s.isOngoing(now));
    if (sameDay(day, now) && !hasOngoing) {
      sessions.add(_makeSession(_demo, DateTime(day.year, day.month, day.day, now.hour)));
    }
    sessions.sort((a, b) => a.start.compareTo(b.start));
    return sessions;
  }

  /// Dựng lại buổi học từ mã, ví dụ "MOB301-20261228-0700". Mã sai dạng thì trả về null.
  static ClassSession? fromId(String id) {
    final match = RegExp(r'^(\w+)-(\d{4})(\d\d)(\d\d)-(\d\d)(\d\d)$').firstMatch(id);
    if (match == null) return null;
    int number(int group) => int.parse(match.group(group)!); // lấy một nhóm chữ số thành số
    final start = DateTime(number(2), number(3), number(4), number(5), number(6));
    for (final slot in _slots) {
      final sameTime =
          slot.weekday == start.weekday && slot.hour == start.hour && slot.minute == start.minute;
      if (sameTime && slot.code == match.group(1)) return _makeSession(slot, start);
    }
    return _makeSession(_demo, start); // không có trong thời khóa biểu: là buổi thực hành
  }

  // ---------- Lịch sử điểm danh mẫu ----------

  /// Lịch sử mẫu của sinh viên sv1 trong hai tuần cố định, trước khi app có máy chủ.
  static List<AttendanceRecord> sampleHistory() {
    final firstDay = DateTime(2026, 12, 13); // ngày bắt đầu của dữ liệu mẫu
    final records = <AttendanceRecord>[];
    var count = 0; // đếm số buổi học đã xét
    for (var i = 0; i < 14; i++) {
      final day = addDays(firstDay, i);
      for (final session in forDay(day, day)) {
        // forDay thêm buổi thực hành lúc 0 giờ vì coi "day" là hôm nay; bỏ buổi đó đi
        if (session.start.hour == 0) continue;
        count++;
        if (count % 7 == 0) continue; // cứ 7 buổi thì vắng 1 buổi
        final minutes = count % 5 == 0 ? 18 : 4; // cứ 5 buổi thì đi trễ 1 buổi
        records.add(AttendanceRecord(
          studentId: student.id,
          session: session,
          checkedAt: session.start.add(Duration(minutes: minutes)),
        ));
      }
    }
    return records;
  }
}
