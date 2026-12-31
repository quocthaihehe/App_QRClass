import 'package:qrclass/Models/SessionModel.dart';
import 'package:qrclass/Models/UserModel.dart';
import 'package:qrclass/Utils/Format.dart';

UserModel createUser(String id, String name, String code, UserRole role) {
  UserModel user = UserModel();
  user.id = id;
  user.name = name;
  user.email = '$id@qrclass.app';
  user.code = code;
  user.role = role;
  user.department = 'Khoa Công nghệ thông tin';
  return user;
}

/// [id] có dạng MÃMÔN-yyyyMMdd-HHmm như server
SessionModel createSession(DateTime start, {int minutes = 150, String course = 'MOB301'}) {
  SessionModel session = SessionModel();
  session.id = '$course-${dayParam(start).replaceAll('-', '')}-${two(start.hour)}${two(start.minute)}';
  session.courseCode = course;
  session.courseName = 'Lập trình thiết bị di động';
  session.room = 'A2-05.03';
  session.lecturerId = 'gv1';
  session.lecturerName = 'Nguyễn Văn An';
  session.start = start;
  session.end = start.add(Duration(minutes: minutes));
  return session;
}

/// Tài khoản và danh sách lớp bịa ra để test
class MockSeed {
  static const String password = '123456';

  static final UserModel student = createUser('sv1', 'Nguyễn Quốc Thái', '2280601234', UserRole.student);
  static final UserModel lecturer = createUser('gv1', 'Nguyễn Văn An', 'GV0123', UserRole.lecturer);

  static final List<UserModel> classmates = [
    createUser('sv2', 'Trần Minh Anh', '2280601301', UserRole.student),
    createUser('sv3', 'Lê Hoàng Phúc', '2280601302', UserRole.student),
    createUser('sv4', 'Phạm Gia Hân', '2280601303', UserRole.student),
    createUser('sv5', 'Võ Thanh Tùng', '2280601304', UserRole.student),
    createUser('sv6', 'Đặng Khánh Linh', '2280601305', UserRole.student),
    createUser('sv7', 'Bùi Anh Khoa', '2280601306', UserRole.student),
    createUser('sv8', 'Ngô Thùy Dương', '2280601307', UserRole.student),
    createUser('sv9', 'Huỳnh Đức Trí', '2280601308', UserRole.student),
  ];

  static final List<UserModel> roster = [student, ...classmates];
}
