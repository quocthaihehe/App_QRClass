import '../../Models/ApiResponse.dart';
import '../../Models/LeaveModel.dart';
import '../../Models/NoteModel.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Models/UserModel.dart';
import '../../Repository/AuthRepository.dart';
import '../../Repository/FaceRepository.dart';
import '../../Repository/LeaveRepository.dart';
import '../../Repository/SurpriseRepository.dart';
import '../../Utils/Format.dart';
import '../Common/LoadService.dart';

class NotificationService extends LoadService {
  UserModel user;
  LeaveRepository _leaveRepository;
  SurpriseRepository _surpriseRepository;
  AuthRepository _authRepository;
  FaceRepository _faceRepository;

  List<NoteModel> notes = [];

  NotificationService({
    required this.user,
    required LeaveRepository leaveRepository,
    required SurpriseRepository surpriseRepository,
    required AuthRepository authRepository,
    required FaceRepository faceRepository,
  })  : _leaveRepository = leaveRepository,
        _surpriseRepository = surpriseRepository,
        _authRepository = authRepository,
        _faceRepository = faceRepository {
    _leaveRepository.changes.addListener(load);
    _surpriseRepository.changes.addListener(load);
    _faceRepository.changes.addListener(load);
    load();
  }

  bool get needsAction {
    for (NoteModel note in notes) {
      if (note.needsAction) return true;
    }
    return false;
  }

  @override
  Future<void> fetch() async {
    if (user.isStudent) {
      await _fetchStudent();
    } else {
      await _fetchLecturer();
    }
  }

  Future<void> _fetchStudent() async {
    var (response, response1) = await (
      _surpriseRepository.getMyChecks(),
      _leaveRepository.getLeaves(),
    ).wait;
    if (!response.status) return loadFail(response.message);
    if (!response1.status) return loadFail(response1.message);

    List<NoteModel> result = [];
    if (response.data!.isNotEmpty) {
      result.add(_activeCheckNote(response.data!.first));
    }
    for (LeaveModel leave in response1.data!) {
      if (!leave.isPending) result.add(_reviewedLeaveNote(leave));
    }
    notes = result;
    loadSuccess();
  }

  Future<void> _fetchLecturer() async {
    // 4 API không phụ thuộc nhau nên gọi cùng lúc
    var (response, response1, response2, response3) = await (
      _authRepository.getDeviceChanges(),
      _faceRepository.getFaceChanges(),
      _leaveRepository.getLeaves(),
      _surpriseRepository.getMyChecks(),
    ).wait;
    for (ApiResponse item in [response, response1, response2, response3]) {
      if (!item.status) return loadFail(item.message);
    }

    List<NoteModel> result = [];
    int requests = response.data!.length + response1.data!.length;
    if (requests > 0) {
      result.add(_changeRequestNote(requests));
    }
    for (LeaveModel leave in response2.data!) {
      if (leave.isPending) result.add(_newLeaveNote(leave));
    }
    for (SurpriseCheckModel check in response3.data!.take(3)) {
      result.add(_checkResultNote(check));
    }
    notes = result;
    loadSuccess();
  }

  NoteModel _activeCheckNote(SurpriseCheckModel check) {
    int left = check.secondsLeft(DateTime.now());
    NoteModel note = NoteModel();
    note.title = 'Điểm danh bất ngờ môn ${check.courseName}, còn $left giây.';
    note.time = 'Chạm để xác thực ngay';
    note.route = '/surprise/${check.id}';
    note.needsAction = true;
    return note;
  }

  NoteModel _reviewedLeaveNote(LeaveModel leave) {
    String result = 'bị từ chối';
    if (leave.status == LeaveStatus.approved) {
      result = 'đã được duyệt';
    }
    DateTime time = leave.createdAt;
    if (leave.reviewedAt != null) {
      time = leave.reviewedAt!;
    }
    NoteModel note = NoteModel();
    note.title = 'Đơn nghỉ môn ${leave.courseName} ngày ${dm(leave.sessionStart)} $result.';
    note.time = dmy(time);
    note.route = '/leave';
    note.isTab = true;
    return note;
  }

  NoteModel _changeRequestNote(int count) {
    NoteModel note = NoteModel();
    note.title = '$count yêu cầu đổi điện thoại hoặc khuôn mặt đang chờ duyệt.';
    note.time = 'Chạm để xem';
    note.route = '/device-changes';
    note.needsAction = true;
    return note;
  }

  NoteModel _newLeaveNote(LeaveModel leave) {
    NoteModel note = NoteModel();
    note.title = '${leave.studentName} xin nghỉ buổi ${leave.courseName} ngày ${dm(leave.sessionStart)}.';
    note.time = 'Gửi ngày ${dmy(leave.createdAt)}';
    note.route = '/leave';
    note.isTab = true;
    note.needsAction = true;
    return note;
  }

  NoteModel _checkResultNote(SurpriseCheckModel check) {
    NoteModel note = NoteModel();
    note.title = 'Điểm danh bất ngờ ${check.courseName}: ${check.verifiedCount} sinh viên đã xác thực.';
    note.time = '${hm(check.createdAt)} ngày ${dm(check.createdAt)}';
    note.route = '/session/${check.sessionId}/attendees';
    return note;
  }

  @override
  void dispose() {
    _leaveRepository.changes.removeListener(load);
    _surpriseRepository.changes.removeListener(load);
    _faceRepository.changes.removeListener(load);
    super.dispose();
  }
}
