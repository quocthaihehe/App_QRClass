enum AttendanceStatus { present, late, absent, excused }

String statusLabel(AttendanceStatus status) {
  if (status == AttendanceStatus.present) return 'Có mặt';
  if (status == AttendanceStatus.late) return 'Trễ';
  if (status == AttendanceStatus.absent) return 'Vắng';
  return 'Có phép';
}

bool isAttendedStatus(AttendanceStatus? status) {
  return status == AttendanceStatus.present || status == AttendanceStatus.late;
}

class AttendanceModel {
  String id = '';
  String sessionId = '';
  String studentId = '';
  String studentName = '';
  String courseCode = '';
  String courseName = '';
  String room = '';
  DateTime sessionStart = DateTime(2000);
  DateTime checkedAt = DateTime(2000);
  AttendanceStatus status = AttendanceStatus.absent;

  /// Giảng viên sửa tay thì có tên người sửa và giờ sửa
  bool manual = false;
  String editedByName = '';
  DateTime? editedAt;

  /// Buổi mẫu, không tính vào số buổi
  bool isDemo = false;

  AttendanceModel();

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    AttendanceModel record = AttendanceModel();
    record.id = json['id'];
    record.sessionId = json['sessionId'];
    record.studentId = json['studentId'];
    record.studentName = json['studentName'];
    record.courseCode = json['courseCode'];
    record.courseName = json['courseName'];
    record.room = json['room'];
    record.sessionStart = DateTime.parse(json['sessionStart']).toLocal();
    record.checkedAt = DateTime.parse(json['checkedAt']).toLocal();
    record.status = AttendanceStatus.values.byName(json['status']);
    record.manual = json['manual'];
    if (json['editedByName'] != null) {
      record.editedByName = json['editedByName'];
    }
    if (json['editedAt'] != null) {
      record.editedAt = DateTime.parse(json['editedAt']).toLocal();
    }
    record.isDemo = json['isDemo'] == true;
    return record;
  }

  bool get isAttended {
    return isAttendedStatus(status);
  }

  bool get isEdited {
    return editedByName != '' && editedAt != null;
  }
}
