import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/ScheduleModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/UserModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/ScheduleRepository.dart';
import '../../Utils/Format.dart';

class ScheduleService {
  ScheduleRepository scheduleRepository;
  AttendanceRepository attendanceRepository;

  ScheduleService(this.scheduleRepository, this.attendanceRepository);

  late Listenable changes = Listenable.merge([
    scheduleRepository.changes,
    attendanceRepository.changes,
  ]);

  Future<ApiResponse<ScheduleModel>> getWeek(UserModel user, DateTime monday) {
    if (user.isStudent) return getStudentWeek(monday);
    return getLecturerWeek(monday);
  }

  Future<ApiResponse<ScheduleModel>> getStudentWeek(DateTime monday) async {
    var (response, response1) = await (
      scheduleRepository.getSessions(monday, addDays(monday, 6)),
      attendanceRepository.getMyAttendance(),
    ).wait;
    if (!response.status) return response.failed();
    if (!response1.status) return response1.failed();

    ScheduleModel schedule = ScheduleModel();
    schedule.sessions = response.data!;
    for (AttendanceModel record in response1.data!) {
      schedule.statuses[record.sessionId] = record.status;
    }
    return ApiResponse(status: true, data: schedule);
  }

  Future<ApiResponse<ScheduleModel>> getLecturerWeek(DateTime monday) async {
    var response = await scheduleRepository.getSessions(monday, addDays(monday, 6));
    if (!response.status) return response.failed();

    // Phải có danh sách buổi rồi mới đếm được số có mặt nên gọi lần lượt
    List<String> ids = [];
    for (SessionModel session in response.data!) {
      ids.add(session.id);
    }
    var response1 = await attendanceRepository.getCounts(ids);
    if (!response1.status) return response1.failed();

    ScheduleModel schedule = ScheduleModel();
    schedule.sessions = response.data!;
    schedule.counts = response1.data!;
    return ApiResponse(status: true, data: schedule);
  }

  Future<ApiResponse<List<SessionModel>>> getUpcoming(int days) async {
    DateTime now = DateTime.now();
    var response = await scheduleRepository.getSessions(now, addDays(now, days));
    if (!response.status) return response.failed();

    List<SessionModel> sessions = [];
    for (SessionModel session in response.data!) {
      if (!session.hasEnded(now)) sessions.add(session);
    }
    return ApiResponse(status: true, data: sessions);
  }
}
