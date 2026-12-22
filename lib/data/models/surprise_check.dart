class SurpriseResponse {
  const SurpriseResponse({
    required this.studentId,
    required this.studentName,
    required this.verifiedAt,
    required this.faceMatched,
  });

  final String studentId;
  final String studentName;
  final DateTime verifiedAt;
  final bool faceMatched;

  Map<String, dynamic> toJson() => {
        'studentId': studentId,
        'studentName': studentName,
        'verifiedAt': verifiedAt.toIso8601String(),
        'faceMatched': faceMatched,
      };

  factory SurpriseResponse.fromJson(Map<String, dynamic> j) => SurpriseResponse(
        studentId: j['studentId'] as String,
        studentName: j['studentName'] as String,
        verifiedAt: DateTime.parse(j['verifiedAt'] as String).toLocal(),
        faceMatched: j['faceMatched'] as bool,
      );
}

class SurpriseCheck {
  const SurpriseCheck({
    required this.id,
    required this.sessionId,
    required this.courseCode,
    required this.courseName,
    required this.room,
    required this.lecturerId,
    required this.lecturerName,
    required this.createdAt,
    required this.expiresAt,
    this.responses = const [],
  });

  static const int defaultDurationSeconds = 60;

  final String id;
  final String sessionId;
  final String courseCode;
  final String courseName;
  final String room;
  final String lecturerId;
  final String lecturerName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final List<SurpriseResponse> responses;

  bool isActive(DateTime now) => now.isBefore(expiresAt);

  bool hasEnded(DateTime now) => !isActive(now);

  Duration remaining(DateTime now) {
    final diff = expiresAt.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  int secondsLeft(DateTime now) {
    final ms = remaining(now).inMilliseconds;
    if (ms <= 0) return 0;
    return ((ms + 999) ~/ 1000).clamp(0, durationSeconds);
  }

  int get durationSeconds {
    final s = expiresAt.difference(createdAt).inSeconds;
    return s <= 0 ? defaultDurationSeconds : s;
  }

  double progress(DateTime now) {
    final total = expiresAt.difference(createdAt).inMilliseconds;
    if (total <= 0) return 0;
    return (remaining(now).inMilliseconds / total).clamp(0.0, 1.0).toDouble();
  }

  SurpriseResponse? responseFor(String studentId) {
    for (final r in responses) {
      if (r.studentId == studentId) return r;
    }
    return null;
  }

  bool hasVerified(String studentId) =>
      responses.any((r) => r.studentId == studentId && r.faceMatched);

  SurpriseCheck withResponse(SurpriseResponse response) {
    final updated = [
      for (final r in responses)
        if (r.studentId != response.studentId) r,
      response,
    ];
    return SurpriseCheck(
      id: id,
      sessionId: sessionId,
      courseCode: courseCode,
      courseName: courseName,
      room: room,
      lecturerId: lecturerId,
      lecturerName: lecturerName,
      createdAt: createdAt,
      expiresAt: expiresAt,
      responses: updated,
    );
  }

  /// Dữ liệu từ server: hạn tính từ số mili giây còn lại theo đồng hồ của máy này.
  factory SurpriseCheck.fromServer(Map<String, dynamic> j) {
    final duration = Duration(seconds: (j['durationSeconds'] as num).toInt());
    final remaining = Duration(milliseconds: (j['remainingMs'] as num).toInt());
    final running = remaining > Duration.zero;
    final created = DateTime.parse(j['createdAt'] as String).toLocal();
    final expires = running ? DateTime.now().add(remaining) : created.add(duration);
    return SurpriseCheck(
      id: j['id'] as String,
      sessionId: j['sessionId'] as String,
      courseCode: j['courseCode'] as String,
      courseName: j['courseName'] as String,
      room: j['room'] as String,
      lecturerId: j['lecturerId'] as String,
      lecturerName: j['lecturerName'] as String,
      createdAt: running ? expires.subtract(duration) : created,
      // Máy chạy chậm hơn server thì lượt đã hết vẫn phải coi là hết.
      expiresAt: running || expires.isBefore(DateTime.now()) ? expires : DateTime.now(),
      responses: (j['responses'] as List)
          .map((e) => SurpriseResponse.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionId': sessionId,
        'courseCode': courseCode,
        'courseName': courseName,
        'room': room,
        'lecturerId': lecturerId,
        'lecturerName': lecturerName,
        'createdAt': createdAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        'responses': responses.map((e) => e.toJson()).toList(),
      };

  factory SurpriseCheck.fromJson(Map<String, dynamic> j) => SurpriseCheck(
        id: j['id'] as String,
        sessionId: j['sessionId'] as String,
        courseCode: j['courseCode'] as String,
        courseName: j['courseName'] as String,
        room: j['room'] as String,
        lecturerId: j['lecturerId'] as String,
        lecturerName: j['lecturerName'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        expiresAt: DateTime.parse(j['expiresAt'] as String),
        responses: ((j['responses'] as List?) ?? const [])
            .map((e) => SurpriseResponse.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
