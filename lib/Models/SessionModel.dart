class SessionModel {
  String id = '';
  String courseCode = '';
  String courseName = '';
  String room = '';
  String lecturerId = '';
  String lecturerName = '';
  DateTime start = DateTime(2000);
  DateTime end = DateTime(2000);

  SessionModel();

  /// Server trả giờ UTC, đổi về giờ máy
  factory SessionModel.fromJson(Map<String, dynamic> json) {
    SessionModel session = SessionModel();
    session.id = json['id'];
    session.courseCode = json['courseCode'];
    session.courseName = json['courseName'];
    session.room = json['room'];
    session.lecturerId = json['lecturerId'];
    if (json['lecturerName'] != null) {
      session.lecturerName = json['lecturerName'];
    }
    session.start = DateTime.parse(json['start']).toLocal();
    session.end = DateTime.parse(json['end']).toLocal();
    return session;
  }

  bool isUpcoming(DateTime now) {
    return now.isBefore(start);
  }

  bool isOngoing(DateTime now) {
    return !now.isBefore(start) && now.isBefore(end);
  }

  bool hasEnded(DateTime now) {
    return !now.isBefore(end);
  }

  Duration remaining(DateTime now) {
    return end.difference(now);
  }

  double progress(DateTime now) {
    int total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    double value = now.difference(start).inSeconds / total;
    return value.clamp(0.0, 1.0);
  }
}
