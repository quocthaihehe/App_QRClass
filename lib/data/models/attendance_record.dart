enum AttendanceStatus { present, late }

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
    required this.lat,
    required this.lng,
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
  final double lat;
  final double lng;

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
        'lat': lat,
        'lng': lng,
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
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
      );
}
