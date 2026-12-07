import 'package:flutter/foundation.dart';

import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

class LeaveViewModel extends ChangeNotifier {
  LeaveViewModel({required this.user, required LeaveRepository leaves}) : _leaves = leaves {
    _leaves.changes.addListener(load);
    load();
  }

  final AppUser user;
  final LeaveRepository _leaves;
  bool _disposed = false;

  List<LeaveRequest> requests = const [];
  bool loading = true;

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
    notifyListeners();
  }

  Future<void> load() async {
    final list = isStudent
        ? await _leaves.forStudent(user.id)
        : await _leaves.forLecturer(user.id);
    if (_disposed) return;
    requests = list;
    loading = false;
    notifyListeners();
  }

  Future<void> review(LeaveRequest r, {required bool approved}) {
    return _leaves.review(
      r.id,
      approved: approved,
      note: approved ? 'Đã nhận đơn.' : 'Mời em gặp thầy để trao đổi thêm.',
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _leaves.changes.removeListener(load);
    super.dispose();
  }
}
