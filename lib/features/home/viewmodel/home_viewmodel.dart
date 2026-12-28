import 'dart:async';

import '../../../core/utils/base_view_model.dart';
import '../../../core/utils/format.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../schedule/viewmodel/session_status.dart';

/// Dữ liệu của Trang chủ.
class HomeViewModel extends BaseViewModel {
  HomeViewModel(this.user, this._schedule, this.status, this._notifier) {
    _notifier.addListener(load); // dữ liệu ở nơi khác đổi thì tải lại
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => load()); // và cứ 30 giây một lần
    load();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final SessionStatus status; // nhãn có mặt / vắng / sĩ số
  final DataNotifier _notifier;
  late final Timer _timer;

  DateTime selectedDay = dateOnly(DateTime.now()); // ngày đang xem
  List<ClassSession> sessions = []; // các buổi trong ngày đang xem
  ClassSession? ongoing; // buổi đang diễn ra
  bool loading = true;
  String? error;

  bool get isToday => sameDay(selectedDay, DateTime.now());

  /// 7 ngày của tuần này, bắt đầu từ thứ hai.
  List<DateTime> get weekDays {
    final monday = mondayOf(DateTime.now());
    return [for (var i = 0; i < 7; i++) addDays(monday, i)];
  }

  /// Chọn ngày khác trên dải ngày.
  void selectDay(DateTime day) {
    selectedDay = day;
    load();
  }

  Future<void> load() async {
    sessions = _schedule.sessionsOn(selectedDay, user);
    ongoing = _schedule.ongoing(user);
    notifyListeners(); // lịch có sẵn trong app nên hiện ngay
    try {
      final needed = [...sessions]; // chép danh sách các buổi đang hiện
      if (ongoing != null) needed.add(ongoing!); // thêm buổi trên thẻ "Đang diễn ra"
      await status.load(needed); // hỏi máy chủ trạng thái của các buổi này
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel(); // dừng hẹn giờ
    _notifier.removeListener(load); // thôi lắng nghe
    super.dispose();
  }
}
