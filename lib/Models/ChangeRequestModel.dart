enum ChangeKind { device, face }

class ChangeRequestModel {
  ChangeKind kind = ChangeKind.device;
  String id = '';
  String studentId = '';
  String studentName = '';
  String studentCode = '';
  DateTime createdAt = DateTime(2000);

  /// Tên sinh viên khác có khuôn mặt giống, không có thì để trống
  String duplicateOf = '';

  ChangeRequestModel();

  factory ChangeRequestModel.fromJson(ChangeKind kind, Map<String, dynamic> json) {
    ChangeRequestModel request = ChangeRequestModel();
    request.kind = kind;
    request.id = json['id'];
    request.studentId = json['studentId'];
    request.studentName = json['studentName'];
    request.studentCode = json['studentCode'];
    request.createdAt = DateTime.parse(json['createdAt']).toLocal();
    if (json['duplicateOf'] != null) {
      request.duplicateOf = json['duplicateOf'];
    }
    return request;
  }
}
