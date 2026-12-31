class SurpriseResponseModel {
  String studentId = '';
  String studentName = '';
  DateTime verifiedAt = DateTime(2000);
  bool faceMatched = false;

  SurpriseResponseModel();

  factory SurpriseResponseModel.fromJson(Map<String, dynamic> json) {
    SurpriseResponseModel response = SurpriseResponseModel();
    response.studentId = json['studentId'];
    response.studentName = json['studentName'];
    response.verifiedAt = DateTime.parse(json['verifiedAt']).toLocal();
    response.faceMatched = json['faceMatched'];
    return response;
  }
}

class SurpriseCheckModel {
  String id = '';
  String sessionId = '';
  String courseCode = '';
  String courseName = '';
  String room = '';
  String lecturerId = '';
  String lecturerName = '';
  DateTime createdAt = DateTime(2000);
  DateTime expiresAt = DateTime(2000);
  int durationSeconds = 60;
  List<SurpriseResponseModel> responses = [];

  SurpriseCheckModel();

  factory SurpriseCheckModel.fromJson(Map<String, dynamic> json) {
    SurpriseCheckModel check = SurpriseCheckModel();
    check.id = json['id'];
    check.sessionId = json['sessionId'];
    check.courseCode = json['courseCode'];
    check.courseName = json['courseName'];
    check.room = json['room'];
    check.lecturerId = json['lecturerId'];
    check.lecturerName = json['lecturerName'];
    check.createdAt = DateTime.parse(json['createdAt']).toLocal();
    check.durationSeconds = json['durationSeconds'];
    // Tính theo giờ của điện thoại, vì có thể lệch giờ server
    check.expiresAt = DateTime.now().add(Duration(milliseconds: json['remainingMs']));
    for (var item in json['responses']) {
      check.responses.add(SurpriseResponseModel.fromJson(item));
    }
    return check;
  }

  bool isActive(DateTime now) {
    return now.isBefore(expiresAt);
  }

  Duration remaining(DateTime now) {
    if (!isActive(now)) return Duration.zero;
    return expiresAt.difference(now);
  }

  int secondsLeft(DateTime now) {
    int seconds = (remaining(now).inMilliseconds / 1000).ceil();
    return seconds.clamp(0, durationSeconds);
  }

  SurpriseResponseModel? responseFor(String studentId) {
    for (SurpriseResponseModel response in responses) {
      if (response.studentId == studentId) return response;
    }
    return null;
  }

  int get verifiedCount {
    int count = 0;
    for (SurpriseResponseModel response in responses) {
      if (response.faceMatched) count++;
    }
    return count;
  }
}
