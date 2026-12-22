enum AttendanceStatus { present, late, absent, excused }

extension AttendanceStatusX on AttendanceStatus {
  bool get isAttended => this == AttendanceStatus.present || this == AttendanceStatus.late;

  String get label => switch (this) {
        AttendanceStatus.present => 'Có mặt',
        AttendanceStatus.late => 'Trễ',
        AttendanceStatus.absent => 'Vắng',
        AttendanceStatus.excused => 'Có phép',
      };
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.courseCode,
    required this.courseName,
    required this.room,
    required this.sessionStart,
    required this.checkedAt,
    required this.status,
    required this.manual,
    this.editedById,
    this.editedByName,
    this.editedAt,
    this.isDemo = false,
  });

  final String id;
  final String sessionId;
  final String studentId;
  final String studentName;
  final String courseCode;
  final String courseName;
  final String room;
  final DateTime sessionStart;
  final DateTime checkedAt;
  final AttendanceStatus status;
  final bool manual;
  final String? editedById;
  final String? editedByName;
  final DateTime? editedAt;

  /// Lượt của buổi mẫu, không tính vào số buổi.
  final bool isDemo;

  bool get isAttended => status.isAttended;
  bool get isEdited => editedByName != null && editedAt != null;

  AttendanceRecord copyWith({
    DateTime? checkedAt,
    AttendanceStatus? status,
    bool? manual,
    String? editedById,
    String? editedByName,
    DateTime? editedAt,
  }) {
    return AttendanceRecord(
      id: id,
      sessionId: sessionId,
      studentId: studentId,
      studentName: studentName,
      courseCode: courseCode,
      courseName: courseName,
      room: room,
      sessionStart: sessionStart,
      checkedAt: checkedAt ?? this.checkedAt,
      status: status ?? this.status,
      manual: manual ?? this.manual,
      editedById: editedById ?? this.editedById,
      editedByName: editedByName ?? this.editedByName,
      editedAt: editedAt ?? this.editedAt,
      isDemo: isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'studentId': studentId,
        'studentName': studentName,
        'courseCode': courseCode,
        'courseName': courseName,
        'room': room,
        'sessionStart': sessionStart.toIso8601String(),
        'checkedAt': checkedAt.toIso8601String(),
        'status': status.name,
        'manual': manual,
        'editedById': editedById,
        'editedByName': editedByName,
        'editedAt': editedAt?.toIso8601String(),
        'isDemo': isDemo,
      };

  factory AttendanceRecord.fromJson(Map<String, dynamic> j) => AttendanceRecord(
        id: j['id'] as String,
        sessionId: j['sessionId'] as String,
        studentId: j['studentId'] as String,
        studentName: j['studentName'] as String,
        courseCode: j['courseCode'] as String,
        courseName: j['courseName'] as String,
        room: j['room'] as String,
        sessionStart: DateTime.parse(j['sessionStart'] as String).toLocal(),
        checkedAt: DateTime.parse(j['checkedAt'] as String).toLocal(),
        status: AttendanceStatus.values.byName(j['status'] as String),
        manual: j['manual'] as bool,
        editedById: j['editedById'] as String?,
        editedByName: j['editedByName'] as String?,
        editedAt: j['editedAt'] == null ? null : DateTime.parse(j['editedAt'] as String).toLocal(),
        isDemo: j['isDemo'] as bool? ?? false,
      );
}
