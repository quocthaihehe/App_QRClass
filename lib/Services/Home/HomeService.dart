import 'dart:async';

import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/SessionCountModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/UserModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/ScheduleRepository.dart';
import '../../Utils/AppActivity.dart';
import '../../Utils/Format.dart';
import '../Common/LoadService.dart';

class HomeService extends LoadService {
  UserModel user;
  ScheduleRepository _scheduleRepository;
  AttendanceRepository _attendanceRepository;
  late Timer _timer;

  DateTime _today = dateOnly(DateTime.now());
  DateTime selectedDay = dateOnly(DateTime.now());
  List<SessionModel> sessions = [];
  SessionModel? ongoing;

  Map<String, AttendanceStatus> statuses = {};

  Map<String, SessionCountModel> counts = {};

  HomeService({
    required this.user,
    required ScheduleRepository scheduleRepository,
    required AttendanceRepository attendanceRepository,
  })  : _scheduleRepository = scheduleRepository,
        _attendanceRepository = attendanceRepository {
    _scheduleRepository.changes.addListener(load);
    _attendanceRepository.changes.addListener(load);
    AppActivity.foreground.addListener(_refresh);
    // Mỗi 30 giây tải lại để buổi đang học tự đổi theo giờ
    _timer = Timer.periodic(Duration(seconds: 30), (timer) => _refresh());
    load();
  }

  void _refresh() {
    if (AppActivity.foreground.value) load();
  }

  bool get isToday {
    return sameDay(selectedDay, DateTime.now());
  }

  List<DateTime> get weekDays {
    DateTime monday = mondayOf(DateTime.now());
    List<DateTime> days = [];
    for (int i = 0; i < 7; i++) {
      days.add(addDays(monday, i));
    }
    return days;
  }

  List<SessionModel> get visibleSessions {
    if (!isToday) return sessions;
    List<SessionModel> remaining = [];
    for (SessionModel session in sessions) {
      bool isOngoing = ongoing != null && session.id == ongoing!.id;
      if (!isOngoing && !session.hasEnded(DateTime.now())) {
        remaining.add(session);
      }
    }
    return remaining;
  }

  void selectDay(DateTime day) {
    if (sameDay(day, selectedDay)) return;
    selectedDay = dateOnly(day);
    sessions = [];
    startOver();
  }

  @override
  Future<void> fetch() async {
    _checkNewDay();
    if (user.isStudent) {
      await _fetchStudent(selectedDay);
    } else {
      await _fetchLecturer(selectedDay);
    }
  }

  void _checkNewDay() {
    DateTime today = dateOnly(DateTime.now());
    if (today == _today) return;
    if (selectedDay == _today) selectedDay = today;
    _today = today;
  }

  Future<void> _fetchStudent(DateTime day) async {
    // Hai API không phụ thuộc nhau nên gọi cùng lúc
    var (response, response1) = await (
      _scheduleRepository.getSessionsOn(day),
      _attendanceRepository.getMyAttendance(),
    ).wait;
    // Gọi sau vì lịch hôm nay vừa tải ở trên, không tốn thêm lần gọi server
    ApiResponse<SessionModel> response2 = await _scheduleRepository.getOngoing(DateTime.now());

    // Đang tải mà đã chọn ngày khác thì bỏ kết quả này
    if (day != selectedDay) return;
    for (ApiResponse item in [response, response1, response2]) {
      if (!item.status) return loadFail(item.message);
    }

    sessions = response.data!;
    ongoing = response2.data;
    statuses = {};
    for (AttendanceModel record in response1.data!) {
      statuses[record.sessionId] = record.status;
    }
    loadSuccess();
  }

  Future<void> _fetchLecturer(DateTime day) async {
    ApiResponse<List<SessionModel>> response = await _scheduleRepository.getSessionsOn(day);
    if (!response.status) return loadFail(response.message);
    ApiResponse<SessionModel> response1 = await _scheduleRepository.getOngoing(DateTime.now());
    if (!response1.status) return loadFail(response1.message);

    // Phải có danh sách buổi rồi mới đếm được số có mặt nên gọi lần lượt
    List<String> ids = [];
    for (SessionModel session in response.data!) {
      ids.add(session.id);
    }
    if (response1.data != null && !ids.contains(response1.data!.id)) {
      ids.add(response1.data!.id);
    }
    ApiResponse<Map<String, SessionCountModel>> response2 = await _attendanceRepository.getCounts(ids);
    if (day != selectedDay) return;
    if (!response2.status) return loadFail(response2.message);

    sessions = response.data!;
    ongoing = response1.data;
    counts = response2.data!;
    loadSuccess();
  }

  @override
  void dispose() {
    _timer.cancel();
    _scheduleRepository.changes.removeListener(load);
    _attendanceRepository.changes.removeListener(load);
    AppActivity.foreground.removeListener(_refresh);
    super.dispose();
  }
}
