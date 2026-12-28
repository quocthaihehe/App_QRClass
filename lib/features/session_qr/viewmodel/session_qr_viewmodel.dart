import 'dart:async';

import '../../../core/utils/base_view_model.dart';
import '../../../core/utils/qr_timer.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/schedule_repository.dart';

/// Dữ liệu của màn mã QR (giảng viên): mở/đóng điểm danh và đổi mã mỗi 60 giây.
class SessionQrViewModel extends BaseViewModel {
  SessionQrViewModel(this.user, this._schedule, this._attendance, this._notifier) {
    _chooseSession();
    _notifier.addListener(refresh);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick()); // chạy mỗi giây
    refresh();
  }

  final AppUser user;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final DataNotifier _notifier;
  late final Timer _timer;

  List<ClassSession> sessions = []; // các buổi dạy hôm nay
  ClassSession? selected; // buổi đang chọn
  bool isOpen = false; // đang mở điểm danh hay không
  int attended = 0; // số người đã có mặt
  bool loading = true;
  String? error;
  String token = ''; // nội dung mã QR, rỗng là chưa có mã
  int secondsLeft = qrSeconds; // số giây còn lại của mã

  int get rosterSize => _attendance.roster.length; // sĩ số

  /// Chọn sẵn một buổi: ưu tiên buổi đang diễn ra, rồi buổi sắp tới, cuối cùng là buổi cuối ngày.
  void _chooseSession() {
    final now = DateTime.now();
    sessions = _schedule.sessionsOn(now, user);
    if (sessions.isEmpty) return; // hôm nay không có lớp
    selected = _schedule.ongoing(user) ??
        sessions.where((s) => s.isUpcoming(now)).firstOrNull ??
        sessions.last;
  }

  /// Giảng viên chọn buổi khác.
  void select(ClassSession session) {
    selected = session;
    token = ''; // bỏ mã của buổi cũ
    refresh();
  }

  /// Hỏi máy chủ: buổi này có đang mở không, bao nhiêu người đã có mặt.
  Future<void> refresh() async {
    final session = selected;
    if (session != null) {
      try {
        final open = await _attendance.isOpen(session.id);
        final records = await _attendance.forSession(session.id);
        if (session != selected) return; // người dùng vừa chọn buổi khác, bỏ kết quả cũ
        isOpen = open;
        attended = records.length;
        error = null;
      } on AppException catch (e) {
        error = e.message;
      }
    }
    loading = false;
    notifyListeners();
    await _updateQr();
  }

  /// Mở nếu đang đóng, đóng nếu đang mở.
  Future<void> toggleOpen() async {
    try {
      await _attendance.setOpen(selected!, !isOpen); // xong thì notifier tự gọi refresh
    } on AppException catch (e) {
      error = e.message;
      notifyListeners();
    }
  }

  /// Việc cần làm mỗi giây.
  void _tick() {
    final now = DateTime.now();
    secondsLeft = qrSecondsLeft(now); // cập nhật đồng hồ đếm ngược
    notifyListeners();
    if (now.second % 5 == 0) {
      refresh(); // cứ 5 giây cập nhật số người có mặt
    } else {
      _updateQr();
    }
  }

  /// Lấy mã mới nếu mã đang hiện không phải của phút này.
  Future<void> _updateQr() async {
    final session = selected;
    if (session == null || !isOpen) {
      token = ''; // đã đóng điểm danh thì không hiện mã
      return;
    }
    // Phần thứ ba của mã (QRC2|buổi|phút|chữ ký) cho biết mã thuộc phút nào
    final currentSlot = '|${qrSlot(DateTime.now())}|';
    if (token.contains(currentSlot)) return; // mã còn mới
    try {
      final newToken = await _attendance.qrToken(session.id);
      if (session == selected) token = newToken;
    } on AppException {
      token = ''; // chưa lấy được, giây sau thử lại
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    _notifier.removeListener(refresh);
    super.dispose();
  }
}
