import '../../../core/utils/base_view_model.dart';
import '../../../data/data_notifier.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/remote/demo_api.dart';
import '../../../data/repositories/leave_repository.dart';

/// Dữ liệu của màn đơn nghỉ. Sinh viên xem đơn của mình, giảng viên duyệt đơn.
class LeaveViewModel extends BaseViewModel {
  LeaveViewModel(this.user, this._leaves, this._notifier) {
    _notifier.addListener(load);
    load();
  }

  final AppUser user;
  final LeaveRepository _leaves;
  final DataNotifier _notifier;

  List<LeaveRequest> requests = []; // tất cả đơn
  bool loading = true;
  String? error;
  bool showPending = true; // giảng viên: đang xem thẻ "Chờ duyệt" hay "Đã xử lý"

  bool get isStudent => user.isStudent;

  /// Số đơn đang chờ duyệt.
  int get pendingCount => requests.where((r) => r.isPending).length;

  /// Các đơn cần hiện trên màn hình.
  List<LeaveRequest> get visible {
    if (isStudent) return requests; // sinh viên thấy hết đơn của mình
    return requests.where((r) => r.isPending == showPending).toList();
  }

  /// Giảng viên chuyển giữa hai thẻ.
  void setTab(bool pending) {
    showPending = pending;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      requests = await _leaves.all();
      error = null;
    } on AppException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Duyệt hoặc từ chối đơn, kèm lời nhắn có sẵn cho sinh viên.
  Future<void> review(LeaveRequest request, {required bool approved}) {
    return _leaves.review(
      request.id,
      approved: approved,
      note: approved ? 'Đã nhận đơn.' : 'Mời em gặp giảng viên để trao đổi thêm.',
    );
  }

  @override
  void dispose() {
    _notifier.removeListener(load);
    super.dispose();
  }
}
