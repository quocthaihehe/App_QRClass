import '../../../core/errors/app_error.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

class LeaveViewModel extends LoadViewModel {
  LeaveViewModel({required this.user, required LeaveRepository leaves}) : _leaves = leaves {
    _leaves.changes.addListener(load);
    load();
  }

  final AppUser user;
  final LeaveRepository _leaves;

  List<LeaveRequest> requests = const [];

  /// Đơn đang gửi thay đổi lên server, để khóa nút khỏi bấm hai lần.
  final Set<String> busy = <String>{};

  /// Chỉ dùng cho giảng viên: đang xem tab "Chờ duyệt" hay "Đã xử lý".
  bool showPending = true;

  bool get isStudent => user.role == UserRole.student;

  List<LeaveRequest> get pending =>
      requests.where((e) => e.status == LeaveStatus.pending).toList();
  List<LeaveRequest> get handled =>
      requests.where((e) => e.status != LeaveStatus.pending).toList();

  List<LeaveRequest> get visible {
    if (isStudent) return requests;
    return showPending ? pending : handled;
  }

  void setTab(bool pendingTab) {
    showPending = pendingTab;
    notify();
  }

  @override
  Future<bool> fetch() async {
    requests = isStudent
        ? await _leaves.forStudent(user.id)
        : await _leaves.forLecturer(user.id);
    return true;
  }

  /// Từ chối thì phải có [note] để sinh viên biết lý do. Trả câu báo lỗi nếu không lưu được.
  Future<String?> review(LeaveRequest r, {required bool approved, String? note}) =>
      _change(r, () => _leaves.review(r.id, approved: approved, note: note));

  Future<String?> cancel(LeaveRequest r) => _change(r, () => _leaves.cancel(r.id));

  Future<String?> _change(LeaveRequest r, Future<void> Function() run) async {
    if (!busy.add(r.id)) return null;
    notify();
    try {
      await run();
      await load();
      return null;
    } on RepositoryException catch (e) {
      // Đơn đã được xử lý hoặc rút ở máy khác: tải lại để thấy đúng tình trạng.
      if (e.code == ErrorCodes.leaveNotFound) await load();
      return describeLoadError(e);
    } finally {
      busy.remove(r.id);
      notify();
    }
  }

  @override
  void dispose() {
    _leaves.changes.removeListener(load);
    super.dispose();
  }
}
