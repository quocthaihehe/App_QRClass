class ClassSession {
  const ClassSession({
    required this.id,
    required this.courseCode,
    required this.courseName,
    required this.room,
    required this.lecturerId,
    required this.lecturerName,
    required this.start,
    required this.end,
  });

  final String id;
  final String courseCode;
  final String courseName;
  final String room;
  final String lecturerId;
  final String lecturerName;
  final DateTime start;
  final DateTime end;

  /// Server trả giờ UTC dạng ISO 8601; đổi về giờ máy để hiển thị và so sánh.
  factory ClassSession.fromJson(Map<String, dynamic> j) => ClassSession(
        id: j['id'] as String,
        courseCode: j['courseCode'] as String,
        courseName: j['courseName'] as String,
        room: j['room'] as String,
        lecturerId: j['lecturerId'] as String,
        lecturerName: (j['lecturerName'] as String?) ?? '',
        start: DateTime.parse(j['start'] as String).toLocal(),
        end: DateTime.parse(j['end'] as String).toLocal(),
      );

  bool isOngoing(DateTime now) => !now.isBefore(start) && now.isBefore(end);
  bool hasEnded(DateTime now) => !now.isBefore(end);
  bool isUpcoming(DateTime now) => now.isBefore(start);

  Duration remaining(DateTime now) => end.difference(now);

  double progress(DateTime now) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(start).inSeconds / total).clamp(0.0, 1.0).toDouble();
  }
}
