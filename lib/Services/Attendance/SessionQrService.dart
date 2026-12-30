import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/QrTicketModel.dart';
import '../../Models/SessionCountModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/ScheduleRepository.dart';
import '../../Repository/SurpriseRepository.dart';
import '../../Utils/AppActivity.dart';
import '../../Utils/ErrorCodes.dart';
import '../../Utils/Format.dart';
import '../Common/LoadService.dart';

class SessionQrService extends LoadService {
  ScheduleRepository _scheduleRepository;
  AttendanceRepository _attendanceRepository;
  SurpriseRepository _surpriseRepository;

  List<SessionModel> sessions = [];
  SessionModel? selected;
  bool isOpen = false;
  int attended = 0;
  int rosterSize = 0;
  SurpriseCheckModel? surpriseCheck;
  bool busy = false;

  bool visible = true;
  QrTicketModel? ticket;
  bool _loadingQr = false;

  /// Hai số đếm ngược đổi mỗi giây nên tách riêng, chỉ vẽ lại phần đồng hồ
  ValueNotifier<int> secondsLeft = ValueNotifier(0);
  ValueNotifier<int> surpriseLeft = ValueNotifier(0);

  late Timer _timer;
  DateTime _loadedDay = dateOnly(DateTime.now());
  StreamSubscription? _liveSubscription;
  String _liveSessionId = '';

  SessionQrService({
    required ScheduleRepository scheduleRepository,
    required AttendanceRepository attendanceRepository,
    required SurpriseRepository surpriseRepository,
  })  : _scheduleRepository = scheduleRepository,
        _attendanceRepository = attendanceRepository,
        _surpriseRepository = surpriseRepository {
    _scheduleRepository.changes.addListener(load);
    _attendanceRepository.changes.addListener(load);
    _surpriseRepository.changes.addListener(load);
    AppActivity.foreground.addListener(_onForeground);
    _timer = Timer.periodic(Duration(seconds: 1), (timer) => _tick());
    load();
  }

  bool get isSurpriseActive {
    return surpriseCheck != null && surpriseCheck!.isActive(DateTime.now());
  }

  bool get inClass {
    return selected != null && selected!.isOngoing(DateTime.now());
  }

  /// Giữ buổi đang chọn. Chưa chọn thì lấy buổi đang học, rồi buổi sắp tới, rồi buổi cuối
  SessionModel? pickSession(List<SessionModel> list) {
    DateTime now = DateTime.now();
    if (selected != null) {
      for (SessionModel session in list) {
        if (session.id == selected!.id) return session;
      }
    }
    for (SessionModel session in list) {
      if (session.isOngoing(now)) return session;
    }
    for (SessionModel session in list) {
      if (!session.hasEnded(now)) return session;
    }
    if (list.isEmpty) return null;
    return list.last;
  }

  @override
  Future<void> fetch() async {
    SessionModel? before = selected;
    ApiResponse<List<SessionModel>> response = await _scheduleRepository.getSessionsOn(DateTime.now());
    if (!response.status) return loadFail(response.message);

    SessionModel? session = pickSession(response.data!);
    if (session == null) {
      _showNoSession();
      return;
    }

    // 3 API không phụ thuộc nhau nên gọi cùng lúc
    var (response1, response2, response3) = await (
      _attendanceRepository.getIsOpen(session.id),
      _attendanceRepository.getCounts([session.id]),
      _surpriseRepository.getSessionChecks(session.id),
    ).wait;

    // Giảng viên đã chọn buổi khác thì bỏ kết quả này
    if (disposed || selected != before) return;
    for (ApiResponse item in [response1, response2, response3]) {
      if (!item.status) return loadFail(item.message);
    }

    sessions = response.data!;
    selected = session;
    _loadedDay = dateOnly(DateTime.now());
    isOpen = response1.data!;
    if (!isOpen) ticket = null;
    _showCount(response2.data![session.id]);
    surpriseCheck = response3.data!.firstOrNull;
    loadSuccess();
    _watch(session.id);
    _tick();
  }

  void _showNoSession() {
    sessions = [];
    selected = null;
    isOpen = false;
    ticket = null;
    surpriseCheck = null;
    _showCount(null);
    loadSuccess();
    _watch('');
  }

  void _showCount(SessionCountModel? count) {
    attended = 0;
    rosterSize = 0;
    if (count != null) {
      attended = count.attended;
      rosterSize = count.roster;
    }
  }

  void select(SessionModel session) {
    if (selected != null && session.id == selected!.id) return;
    selected = session;
    ticket = null;
    isOpen = false;
    attended = 0;
    surpriseCheck = null;
    _watch(session.id);
    notify();
    load();
  }

  void _watch(String sessionId) {
    if (sessionId == _liveSessionId) return;
    _liveSubscription?.cancel();
    _liveSubscription = null;
    _liveSessionId = sessionId;
    if (sessionId == '') return;
    _liveSubscription = _attendanceRepository.watchSession(sessionId).listen(_onRecords);
  }

  void _onRecords(List<AttendanceModel> records) {
    int count = 0;
    for (AttendanceModel record in records) {
      if (record.isAttended) count++;
    }
    if (count == attended) return;
    attended = count;
    notify();
  }

  /// Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> toggleOpen() async {
    if (selected == null || busy) return '';
    busy = true;
    notify();

    ApiResponse response;
    if (isOpen) {
      response = await _attendanceRepository.closeSession(selected!.id);
    } else {
      response = await _attendanceRepository.openSession(selected!.id);
    }
    if (response.status) await load();
    busy = false;
    notify();

    if (response.status) return '';
    if (response.code == ErrorCodes.sessionEnded) {
      return 'Buổi học đã kết thúc, không mở điểm danh được nữa.';
    }
    return response.message;
  }

  /// Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> sendSurpriseCheck() async {
    if (selected == null) return '';
    ApiResponse<SurpriseCheckModel> response = await _surpriseRepository.createCheck(selected!.id);
    if (!response.status) return response.message;
    if (disposed) return '';
    surpriseCheck = response.data;
    _tick();
    notify();
    return '';
  }

  Future<void> _loadQr() async {
    if (selected == null || _loadingQr) return;
    String sessionId = selected!.id;
    _loadingQr = true;
    ApiResponse<QrTicketModel> response = await _attendanceRepository.getQr(sessionId);
    _loadingQr = false;
    if (disposed || selected == null || selected!.id != sessionId) return;

    if (response.status) {
      ticket = response.data;
      secondsLeft.value = ticket!.secondsLeft(DateTime.now());
      loadError = '';
    } else if (response.code == ErrorCodes.sessionNotOpen) {
      ticket = null;
      isOpen = false;
    } else {
      ticket = null;
      loadError = response.message;
    }
    notify();
  }

  void _onForeground() {
    if (AppActivity.foreground.value) load();
  }

  void _tick() {
    if (disposed || !AppActivity.foreground.value) return;
    DateTime now = DateTime.now();
    if (!sameDay(now, _loadedDay)) {
      // App mở qua đêm thì tải lại buổi của ngày mới
      _loadedDay = dateOnly(now);
      selected = null;
      startOver();
      return;
    }

    int qrLeft = 0;
    if (ticket != null) qrLeft = ticket!.secondsLeft(now);
    secondsLeft.value = qrLeft;
    if (visible && isOpen && qrLeft == 0) _loadQr();

    int checkLeft = 0;
    if (surpriseCheck != null) checkLeft = surpriseCheck!.secondsLeft(now);
    bool changed = (surpriseLeft.value > 0) != (checkLeft > 0);
    surpriseLeft.value = checkLeft;
    if (changed) notify();
  }

  @override
  void dispose() {
    _timer.cancel();
    _liveSubscription?.cancel();
    _scheduleRepository.changes.removeListener(load);
    _attendanceRepository.changes.removeListener(load);
    _surpriseRepository.changes.removeListener(load);
    AppActivity.foreground.removeListener(_onForeground);
    secondsLeft.dispose();
    surpriseLeft.dispose();
    super.dispose();
  }
}
