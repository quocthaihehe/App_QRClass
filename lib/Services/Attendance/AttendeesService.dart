import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Models/UserModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/ScheduleRepository.dart';
import '../../Repository/SurpriseRepository.dart';
import '../Common/LoadService.dart';

class AttendeeRow {
  UserModel student = UserModel();

  AttendanceModel? record;
  SurpriseResponseModel? surpriseResponse;
  bool isJustArrived = false;

  AttendanceStatus get status {
    if (record == null) return AttendanceStatus.absent;
    return record!.status;
  }

  bool get isVerified {
    return surpriseResponse != null && surpriseResponse!.faceMatched;
  }
}

class AttendeesService extends LoadService {
  String sessionId;
  ScheduleRepository _scheduleRepository;
  AttendanceRepository _attendanceRepository;
  SurpriseRepository _surpriseRepository;

  SessionModel? session;
  bool isOpen = false;
  List<UserModel> _students = [];
  List<AttendanceModel> _records = [];
  List<AttendeeRow> rows = [];

  /// Trạng thái đang lọc, null là xem tất cả
  AttendanceStatus? filter;
  bool saving = false;
  DateTime? lastSyncedAt;

  Map<String, DateTime> _highlightUntil = {};

  /// Đã có danh sách đầu tiên chưa, có rồi mới biết ai là người vừa quét
  bool _hasRecords = false;

  SurpriseCheckModel? surpriseCheck;
  ValueNotifier<int> surpriseLeft = ValueNotifier(0);

  late Timer _timer;
  StreamSubscription? _liveSubscription;

  AttendeesService({
    required this.sessionId,
    required ScheduleRepository scheduleRepository,
    required AttendanceRepository attendanceRepository,
    required SurpriseRepository surpriseRepository,
  })  : _scheduleRepository = scheduleRepository,
        _attendanceRepository = attendanceRepository,
        _surpriseRepository = surpriseRepository {
    _liveSubscription = _attendanceRepository.watchSession(sessionId).listen(_onRecords);
    _attendanceRepository.changes.addListener(_loadIsOpen);
    _surpriseRepository.changes.addListener(_loadSurpriseCheck);
    _timer = Timer.periodic(Duration(seconds: 1), (timer) => _tick());
    load();
  }

  ValueListenable<bool> get liveConnected {
    return _attendanceRepository.liveConnected;
  }

  bool get isSurpriseActive {
    return surpriseCheck != null && surpriseCheck!.isActive(DateTime.now());
  }

  bool get inClass {
    return session != null && session!.isOngoing(DateTime.now());
  }

  int count(AttendanceStatus status) {
    int total = 0;
    for (AttendeeRow row in rows) {
      if (row.status == status) total++;
    }
    return total;
  }

  int get attendedCount {
    return count(AttendanceStatus.present) + count(AttendanceStatus.late);
  }

  List<AttendeeRow> get filteredRows {
    if (filter == null) return rows;
    List<AttendeeRow> result = [];
    for (AttendeeRow row in rows) {
      if (row.status == filter) result.add(row);
    }
    return result;
  }

  void setFilter(AttendanceStatus? status) {
    filter = status;
    notify();
  }

  @override
  Future<void> fetch() async {
    ApiResponse<SessionModel> response = await _scheduleRepository.getSession(sessionId);
    if (!response.status) return loadFail(response.message);

    // 4 API không phụ thuộc nhau nên gọi cùng lúc
    var (response1, response2, response3, response4) = await (
      _attendanceRepository.getRoster(sessionId),
      _attendanceRepository.getIsOpen(sessionId),
      _attendanceRepository.getAttendance(sessionId),
      _surpriseRepository.getSessionChecks(sessionId),
    ).wait;
    if (disposed) return;
    for (ApiResponse item in [response1, response2, response3, response4]) {
      if (!item.status) return loadFail(item.message);
    }

    session = response.data;
    _students = response1.data!;
    isOpen = response2.data!;
    _records = response3.data!;
    _hasRecords = true;
    lastSyncedAt = DateTime.now();
    _showSurpriseCheck(response4.data!.firstOrNull);
    loadSuccess();
  }

  void _createRows() {
    DateTime now = DateTime.now();
    Map<String, AttendanceModel> recordOf = {};
    for (AttendanceModel record in _records) {
      recordOf[record.studentId] = record;
    }

    rows = [];
    for (UserModel student in _students) {
      AttendeeRow row = AttendeeRow();
      row.student = student;
      row.record = recordOf[student.id];
      if (surpriseCheck != null) {
        row.surpriseResponse = surpriseCheck!.responseFor(student.id);
      }
      DateTime? until = _highlightUntil[student.id];
      row.isJustArrived = until != null && now.isBefore(until);
      rows.add(row);
    }
  }

  void _showSurpriseCheck(SurpriseCheckModel? check) {
    surpriseCheck = check;
    surpriseLeft.value = 0;
    if (check != null) {
      surpriseLeft.value = check.secondsLeft(DateTime.now());
    }
    _createRows();
  }

  Future<void> _loadIsOpen() async {
    if (loadError != '') return load();
    ApiResponse<bool> response = await _attendanceRepository.getIsOpen(sessionId);
    if (!response.status || response.data == isOpen) return;
    isOpen = response.data!;
    notify();
  }

  Future<void> _loadSurpriseCheck() async {
    ApiResponse<List<SurpriseCheckModel>> response = await _surpriseRepository.getSessionChecks(sessionId);
    if (disposed || !response.status) return;
    _showSurpriseCheck(response.data!.firstOrNull);
    notify();
  }

  void _onRecords(List<AttendanceModel> records) {
    DateTime now = DateTime.now();
    Set<String> before = {};
    for (AttendanceModel record in _records) {
      if (record.isAttended) before.add(record.studentId);
    }
    for (AttendanceModel record in records) {
      // Danh sách đầu tiên là người đã quét từ trước, không phải vừa quét
      if (!_hasRecords) break;
      if (record.isAttended && !record.manual && !before.contains(record.studentId)) {
        _highlightUntil[record.studentId] = now.add(Duration(seconds: 6));
      }
    }
    _records = records;
    _hasRecords = true;
    lastSyncedAt = now;
    _createRows();
    notify();
  }

  void _tick() {
    DateTime now = DateTime.now();
    int left = 0;
    if (surpriseCheck != null) left = surpriseCheck!.secondsLeft(now);
    bool changed = (surpriseLeft.value > 0) != (left > 0);
    surpriseLeft.value = left;

    int highlighted = _highlightUntil.length;
    _highlightUntil.removeWhere((id, until) => !now.isBefore(until));
    if (_highlightUntil.length != highlighted) {
      _createRows();
      changed = true;
    }
    if (changed) notify();
  }

  /// Sửa tay. Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> setStatus(UserModel student, AttendanceStatus status) async {
    if (saving) return '';
    saving = true;
    ApiResponse<AttendanceModel> response =
        await _attendanceRepository.markManual(sessionId, student.id, status);
    saving = false;
    if (!response.status) return response.message;

    // Hiện ngay, không đợi server báo về
    List<AttendanceModel> records = [];
    for (AttendanceModel record in _records) {
      if (record.studentId != student.id) records.add(record);
    }
    records.add(response.data!);
    _records = records;
    _createRows();
    notify();
    return '';
  }

  /// Trả câu báo lỗi, thành công thì trả chuỗi rỗng
  Future<String> sendSurpriseCheck() async {
    ApiResponse<SurpriseCheckModel> response = await _surpriseRepository.createCheck(sessionId);
    if (!response.status) return response.message;
    if (disposed) return '';
    _showSurpriseCheck(response.data);
    notify();
    return '';
  }

  @override
  void dispose() {
    _timer.cancel();
    _liveSubscription?.cancel();
    _attendanceRepository.changes.removeListener(_loadIsOpen);
    _surpriseRepository.changes.removeListener(_loadSurpriseCheck);
    surpriseLeft.dispose();
    super.dispose();
  }
}
