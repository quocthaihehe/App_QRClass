import 'AttendanceModel.dart';
import 'SessionCountModel.dart';
import 'SessionModel.dart';

class ScheduleModel {
  List<SessionModel> sessions = [];
  Map<String, AttendanceStatus> statuses = {};
  Map<String, SessionCountModel> counts = {};
}
