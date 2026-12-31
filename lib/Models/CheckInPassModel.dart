import 'SessionModel.dart';

class CheckInPassModel {
  String ticket = '';
  SessionModel session = SessionModel();
  DateTime expiresAt = DateTime(2000);

  CheckInPassModel();

  factory CheckInPassModel.fromJson(Map<String, dynamic> json) {
    CheckInPassModel pass = CheckInPassModel();
    pass.ticket = json['ticket'];
    pass.session = SessionModel.fromJson(json['session']);
    // Tính theo giờ của điện thoại, vì có thể lệch giờ server
    pass.expiresAt = DateTime.now().add(Duration(seconds: json['seconds']));
    return pass;
  }

  Duration timeLeft(DateTime now) {
    return expiresAt.difference(now);
  }
}
