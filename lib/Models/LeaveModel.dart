enum LeaveStatus { pending, approved, rejected }

class LeaveModel {
  String id = '';
  String studentId = '';
  String studentName = '';
  String studentCode = '';
  String department = '';
  String lecturerId = '';
  String lecturerName = '';
  String sessionId = '';
  String courseCode = '';
  String courseName = '';
  DateTime sessionStart = DateTime(2000);
  String reason = '';
  LeaveStatus status = LeaveStatus.pending;
  DateTime createdAt = DateTime(2000);

  /// Đơn chưa duyệt thì chưa có hai trường này
  DateTime? reviewedAt;
  String note = '';

  // Sinh viên tự điền để in trên đơn, được bỏ trống
  String className = '';
  String phone = '';
  String place = '';

  List<String> attachments = [];

  LeaveModel();

  factory LeaveModel.fromJson(Map<String, dynamic> json) {
    LeaveModel leave = LeaveModel();
    leave.id = json['id'];
    leave.studentId = json['studentId'];
    leave.studentName = json['studentName'];
    leave.lecturerId = json['lecturerId'];
    leave.sessionId = json['sessionId'];
    leave.courseName = json['courseName'];
    leave.sessionStart = DateTime.parse(json['sessionStart']).toLocal();
    leave.reason = json['reason'];
    leave.status = LeaveStatus.values.byName(json['status']);
    leave.createdAt = DateTime.parse(json['createdAt']).toLocal();
    // Server bản cũ chưa trả các trường in trên đơn
    if (json['studentCode'] != null) {
      leave.studentCode = json['studentCode'];
      leave.department = json['department'];
      leave.lecturerName = json['lecturerName'];
      leave.courseCode = json['courseCode'];
      leave.className = json['className'];
      leave.phone = json['phone'];
      leave.place = json['place'];
    }
    if (json['reviewedAt'] != null) {
      leave.reviewedAt = DateTime.parse(json['reviewedAt']).toLocal();
    }
    if (json['note'] != null) {
      leave.note = json['note'];
    }
    if (json['attachments'] != null) {
      for (var path in json['attachments']) {
        leave.attachments.add(path);
      }
    }
    return leave;
  }

  bool get isPending {
    return status == LeaveStatus.pending;
  }
}
