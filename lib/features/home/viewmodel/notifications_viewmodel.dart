import 'package:flutter/foundation.dart';

import '../../../core/utils/format.dart';
import '../../../core/viewmodel/load_view_model.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';

/// [route] là màn mở ra khi chạm. [tab] đúng nếu đó là một thẻ ở thanh dưới.
typedef Note = ({String title, String time, String? route, bool tab, bool needsAction});

/// Thông báo trong app, dựng từ dữ liệu hiện có: đơn nghỉ, yêu cầu chờ duyệt, điểm danh bất ngờ.
class NotificationsViewModel extends LoadViewModel {
  NotificationsViewModel({
    required this.user,
    required LeaveRepository leaves,
    required SurpriseCheckRepository surpriseChecks,
    required AuthRepository auth,
    required FaceRepository face,
  })  : _leaves = leaves,
        _surpriseChecks = surpriseChecks,
        _auth = auth,
        _face = face {
    _merged = Listenable.merge([leaves.changes, surpriseChecks.changes, face.changes]);
    _merged.addListener(load);
    load();
  }

  final AppUser user;
  final LeaveRepository _leaves;
  final SurpriseCheckRepository _surpriseChecks;
  final AuthRepository _auth;
  final FaceRepository _face;
  late final Listenable _merged;

  List<Note> notes = const [];

  /// Có việc đang chờ xử lý: chuông hiện chấm.
  bool get needsAction => notes.any((n) => n.needsAction);

  @override
  Future<bool> fetch() async {
    notes = user.role == UserRole.student ? await _forStudent() : await _forLecturer();
    return true;
  }

  Future<List<Note>> _forStudent() async {
    final now = DateTime.now();
    final active = await _surpriseChecks.activeForStudent(user, now);
    return [
      if (active != null)
        (
          title: 'Điểm danh bất ngờ môn ${active.courseName}, còn ${active.secondsLeft(now)} giây.',
          time: 'Chạm để xác thực ngay',
          route: '/surprise/${active.id}',
          tab: false,
          needsAction: true,
        ),
      for (final l in await _leaves.forStudent(user.id))
        if (l.status != LeaveStatus.pending)
          (
            title: 'Đơn nghỉ môn ${l.courseName} ngày ${dm(l.sessionStart)} '
                '${l.status == LeaveStatus.approved ? 'đã được duyệt' : 'bị từ chối'}.',
            time: dmy(l.reviewedAt ?? l.createdAt),
            route: '/leave',
            tab: true,
            needsAction: false,
          ),
    ];
  }

  Future<List<Note>> _forLecturer() async {
    final requests = [
      ...await _auth.pendingDeviceChanges(),
      ...await _face.pendingChanges(),
    ];
    final leaves = await _leaves.forLecturer(user.id);
    final surprises = await _surpriseChecks.forLecturer(user.id);
    return [
      if (requests.isNotEmpty)
        (
          title: '${requests.length} yêu cầu đổi điện thoại hoặc khuôn mặt đang chờ duyệt.',
          time: 'Chạm để xem',
          route: '/device-changes',
          tab: false,
          needsAction: true,
        ),
      for (final l in leaves)
        if (l.status == LeaveStatus.pending)
          (
            title: '${l.studentName} xin nghỉ buổi ${l.courseName} ngày ${dm(l.sessionStart)}.',
            time: 'Gửi ngày ${dmy(l.createdAt)}',
            route: '/leave',
            tab: true,
            needsAction: true,
          ),
      for (final s in surprises.take(3))
        (
          title: 'Điểm danh bất ngờ ${s.courseName}: '
              '${s.responses.where((r) => r.faceMatched).length} sinh viên đã xác thực.',
          time: '${hm(s.createdAt)} ngày ${dm(s.createdAt)}',
          route: '/session/${s.sessionId}/attendees',
          tab: false,
          needsAction: false,
        ),
    ];
  }

  @override
  void dispose() {
    _merged.removeListener(load);
    super.dispose();
  }
}
