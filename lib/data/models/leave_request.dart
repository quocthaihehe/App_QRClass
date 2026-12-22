enum LeaveStatus { pending, approved, rejected }

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.lecturerId,
    required this.sessionId,
    required this.courseName,
    required this.sessionStart,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.reviewedAt,
    this.note,
    this.attachments = const [],
  });

  final String id;
  final String studentId;
  final String studentName;
  final String lecturerId;
  final String sessionId;
  final String courseName;
  final DateTime sessionStart;
  final String reason;
  final LeaveStatus status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? note;

  /// Đường dẫn ảnh minh chứng: trên server (bản API) hoặc trên máy (trong test).
  final List<String> attachments;

  LeaveRequest review(LeaveStatus newStatus, {String? note}) => LeaveRequest(
        id: id,
        studentId: studentId,
        studentName: studentName,
        lecturerId: lecturerId,
        sessionId: sessionId,
        courseName: courseName,
        sessionStart: sessionStart,
        reason: reason,
        status: newStatus,
        createdAt: createdAt,
        reviewedAt: DateTime.now(),
        note: note,
        attachments: attachments,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'studentId': studentId,
        'studentName': studentName,
        'lecturerId': lecturerId,
        'sessionId': sessionId,
        'courseName': courseName,
        'sessionStart': sessionStart.toIso8601String(),
        'reason': reason,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'reviewedAt': reviewedAt?.toIso8601String(),
        'note': note,
        'attachments': attachments,
      };

  factory LeaveRequest.fromJson(Map<String, dynamic> j) => LeaveRequest(
        id: j['id'] as String,
        studentId: j['studentId'] as String,
        studentName: j['studentName'] as String,
        lecturerId: j['lecturerId'] as String,
        sessionId: j['sessionId'] as String,
        courseName: j['courseName'] as String,
        sessionStart: DateTime.parse(j['sessionStart'] as String).toLocal(),
        reason: j['reason'] as String,
        status: LeaveStatus.values.byName(j['status'] as String),
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
        reviewedAt:
            j['reviewedAt'] == null ? null : DateTime.parse(j['reviewedAt'] as String).toLocal(),
        note: j['note'] as String?,
        attachments: ((j['attachments'] as List?) ?? const []).cast<String>(),
      );
}
