class SessionCountModel {
  String sessionId = '';
  int attended = 0;
  int roster = 0;

  SessionCountModel();

  factory SessionCountModel.fromJson(Map<String, dynamic> json) {
    SessionCountModel count = SessionCountModel();
    count.sessionId = json['sessionId'];
    count.attended = json['attended'];
    count.roster = json['roster'];
    return count;
  }
}
