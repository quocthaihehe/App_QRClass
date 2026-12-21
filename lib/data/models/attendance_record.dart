import '../../core/location/geo.dart';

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
    this.lat,
    this.lng,
    this.accuracyM,
    this.isMock = false,
    this.distanceM,
    this.zone = GeoZone.unknown,
    this.revoked = false,
    this.editedById,
    this.editedByName,
    this.editedAt,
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
  /// Vị trí lúc quét. Lượt giảng viên sửa tay không có vị trí.
  final double? lat;
  final double? lng;
  final double? accuracyM;
  final bool isMock;

  /// Khoảng cách tới tâm của buổi, tính bằng mét.
  final int? distanceM;
  final GeoZone zone;

  /// Giảng viên đã gỡ lượt này; sinh viên không tự quét lại được.
  final bool revoked;
  final String? editedById;
  final String? editedByName;
  final DateTime? editedAt;

  bool get isAttended => status.isAttended;
  bool get isEdited => editedByName != null && editedAt != null;
  bool get hasLocation => lat != null && lng != null;

  AttendanceRecord copyWith({
    DateTime? checkedAt,
    AttendanceStatus? status,
    bool? manual,
    int? distanceM,
    GeoZone? zone,
    bool? revoked,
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
      lat: lat,
      lng: lng,
      accuracyM: accuracyM,
      isMock: isMock,
      distanceM: distanceM ?? this.distanceM,
      zone: zone ?? this.zone,
      revoked: revoked ?? this.revoked,
      editedById: editedById ?? this.editedById,
      editedByName: editedByName ?? this.editedByName,
      editedAt: editedAt ?? this.editedAt,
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
        'lat': lat,
        'lng': lng,
        'accuracyM': accuracyM,
        'isMock': isMock,
        'distanceM': distanceM,
        'zone': zone.name,
        'revoked': revoked,
        'editedById': editedById,
        'editedByName': editedByName,
        'editedAt': editedAt?.toIso8601String(),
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
        // Lượt do giảng viên sửa tay không có tọa độ.
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        accuracyM: (j['accuracyM'] as num?)?.toDouble(),
        isMock: j['isMock'] == true,
        distanceM: (j['distanceM'] as num?)?.round(),
        zone: GeoZoneX.parse(j['zone']),
        revoked: j['revoked'] == true,
        editedById: j['editedById'] as String?,
        editedByName: j['editedByName'] as String?,
        editedAt: j['editedAt'] == null ? null : DateTime.parse(j['editedAt'] as String).toLocal(),
      );
}
