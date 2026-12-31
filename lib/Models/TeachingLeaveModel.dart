/// Đơn xin nghỉ dạy và dạy bù của giảng viên
class TeachingLeaveModel {
  String id = '';
  String lecturerName = '';
  String lecturerCode = '';
  String department = '';
  String sessionId = '';
  String courseCode = '';
  String courseName = '';
  String room = '';
  DateTime sessionStart = DateTime(2000);
  DateTime sessionEnd = DateTime(2000);
  DateTime makeupStart = DateTime(2000);
  String makeupRoom = '';
  String reason = '';
  String phone = '';
  String place = '';
  DateTime createdAt = DateTime(2000);

  TeachingLeaveModel();

  factory TeachingLeaveModel.fromJson(Map<String, dynamic> json) {
    TeachingLeaveModel leave = TeachingLeaveModel();
    leave.id = json['id'];
    leave.lecturerName = json['lecturerName'];
    leave.lecturerCode = json['lecturerCode'];
    leave.department = json['department'];
    leave.sessionId = json['sessionId'];
    leave.courseCode = json['courseCode'];
    leave.courseName = json['courseName'];
    leave.room = json['room'];
    leave.sessionStart = DateTime.parse(json['sessionStart']).toLocal();
    leave.sessionEnd = DateTime.parse(json['sessionEnd']).toLocal();
    leave.makeupStart = DateTime.parse(json['makeupStart']).toLocal();
    leave.makeupRoom = json['makeupRoom'];
    leave.reason = json['reason'];
    leave.phone = json['phone'];
    leave.place = json['place'];
    leave.createdAt = DateTime.parse(json['createdAt']).toLocal();
    return leave;
  }

  /// Buổi dạy bù dài bằng buổi nghỉ
  DateTime get makeupEnd {
    return makeupStart.add(sessionEnd.difference(sessionStart));
  }
}
