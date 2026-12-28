import '../../../core/utils/base_view_model.dart';
import '../../../core/utils/format.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/schedule_repository.dart';
import 'session_status.dart';

/// Dữ liệu của màn Lịch học (xem theo tuần).
class ScheduleViewModel extends BaseViewModel {
  ScheduleViewModel(this.user, this._schedule, this.status, this._notifier) {
    _notifier.addListener(load);
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final SessionStatus status;
  final DataNotifier _notifier;

  DateTime weekStart = mondayOf(DateTime.now()); // thứ hai của tuần đang xem
  Map<DateTime, List<ClassSession>> days = {}; // ngày -> các buổi trong ngày đó
  bool loading = true;
  String? error;

  DateTime get weekEnd => addDays(weekStart, 6); // chủ nhật
  bool get isThisWeek => sameDay(weekStart, mondayOf(DateTime.now()));

  /// Chuyển tuần: -1 là tuần trước, 1 là tuần sau.
  void shiftWeek(int weeks) {
    weekStart = addDays(weekStart, 7 * weeks);
    load();
  }

  void goToThisWeek() {
    weekStart = mondayOf(DateTime.now());
    load();
  }

  Future<void> load() async {
    days = {};
    final all = <ClassSession>[]; // tất cả buổi học trong tuần
    for (var i = 0; i < 7; i++) {
      final day = addDays(weekStart, i);
      final sessions = _schedule.sessionsOn(day, user);
      if (sessions.isEmpty) continue; // ngày không có lớp thì không hiện
      days[day] = sessions;
      all.addAll(sessions);
    }
    notifyListeners();
    try {
      await status.load(all); // hỏi máy chủ trạng thái của các buổi
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _notifier.removeListener(load);
    super.dispose();
  }
}
