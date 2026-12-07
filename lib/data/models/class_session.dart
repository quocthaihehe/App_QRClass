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
