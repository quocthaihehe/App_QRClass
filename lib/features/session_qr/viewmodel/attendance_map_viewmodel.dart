import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/location/geo.dart';
import '../../../core/location/location_service.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/class_session.dart';
import '../../../data/models/geofence.dart';
import '../../../data/repositories/repositories.dart';

/// Một chấm trên bản đồ: lượt điểm danh có vị trí, đã xếp vùng theo tâm đang hiện.
class MapPoint {
  const MapPoint(this.record, this.distanceM, this.zone);

  final AttendanceRecord record;
  final int? distanceM;
  final GeoZone zone;

  bool get revoked => record.revoked;

  /// Đỏ: lượt còn hiệu lực nhưng ngoài vòng hoặc vị trí giả lập. Chỉ lượt này mới có nút gỡ.
  bool get flagged => !revoked && record.isAttended && zone.flagged;
  bool get inside => !revoked && record.isAttended && !zone.flagged;
}

/// Bản đồ điểm danh của giảng viên: vòng tròn quanh tâm, mỗi sinh viên một chấm
/// xanh (trong vòng) hoặc đỏ (ngoài vòng, giả lập), kèm số mét. Gỡ được lượt đỏ.
class AttendanceMapViewModel extends ChangeNotifier {
  AttendanceMapViewModel({
    required this.sessionId,
    required this.lecturer,
    required ScheduleRepository schedule,
    required AttendanceRepository attendance,
    required LocationService location,
  })  : _schedule = schedule,
        _attendance = attendance,
        _location = location {
    _sub = _attendance.watchSession(sessionId).listen(_onRecords);
    _attendance.changes.addListener(_reloadFence);
    load();
  }

  final String sessionId;
  final AppUser lecturer;
  final ScheduleRepository _schedule;
  final AttendanceRepository _attendance;
  final LocationService _location;
  StreamSubscription<List<AttendanceRecord>>? _sub;
  bool _disposed = false;

  ClassSession? session;
  Geofence? fence;
  List<AttendanceRecord> _records = const [];
  List<AppUser> _roster = const [];
  bool loading = true;

  /// Đang gửi một thao tác (dời tâm, đổi bán kính, gỡ).
  bool busy = false;

  /// Bán kính khi đang kéo thanh trượt, chưa gửi lên.
  int? _draftRadius;

  int get radiusM => _draftRadius ?? fence?.radiusM ?? 80;

  /// Các chấm, đỏ trước rồi tới xanh, xa trước gần sau.
  List<MapPoint> get points {
    final f = fence;
    final list = <MapPoint>[];
    for (final r in _records) {
      if (!r.hasLocation) continue;
      if (f == null) {
        list.add(MapPoint(r, r.distanceM, r.zone));
        continue;
      }
      // Tính lại theo tâm và bán kính đang hiện để thanh trượt đổi màu ngay; cùng quy tắc với server.
      final g = Geo.classify(
        lat: r.lat,
        lng: r.lng,
        accuracyM: r.accuracyM,
        isMock: r.isMock,
        fenceLat: f.lat,
        fenceLng: f.lng,
        radiusM: radiusM,
      );
      list.add(MapPoint(r, g.distanceM, g.zone));
    }
    int rank(MapPoint p) => p.flagged ? 0 : (p.inside ? 1 : 2);
    list.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      return (b.distanceM ?? 0).compareTo(a.distanceM ?? 0);
    });
    return list;
  }

  int get insideCount => points.where((p) => p.inside).length;
  int get flaggedCount => points.where((p) => p.flagged).length;
  int get revokedCount => points.where((p) => p.revoked).length;

  /// Lượt có mặt nhưng không có vị trí (giảng viên sửa tay), không vẽ được lên bản đồ.
  int get withoutLocationCount => _records.where((r) => r.isAttended && !r.hasLocation).length;

  Future<void> load() async {
    final s = await _schedule.byId(sessionId);
    final roster = await _attendance.roster();
    final records = await _attendance.forSession(sessionId);
    Geofence? f;
    try {
      f = await _attendance.geofence(sessionId);
    } on AttendanceException {
      f = null;
    }
    if (_disposed) return;
    session = s;
    _roster = roster;
    _records = records;
    fence = f;
    loading = false;
    notifyListeners();
  }

  void _onRecords(List<AttendanceRecord> records) {
    if (_disposed) return;
    _records = records;
    notifyListeners();
  }

  Future<void> _reloadFence() async {
    try {
      final f = await _attendance.geofence(sessionId);
      if (_disposed) return;
      fence = f;
      notifyListeners();
    } on AttendanceException {
      // Giữ tâm đang hiện.
    }
  }

  Future<String?> _run(Future<void> Function() action) async {
    if (busy) return null;
    busy = true;
    notifyListeners();
    try {
      await action();
      return null;
    } on AttendanceException catch (e) {
      return e.code == ErrorCodes.validationFailed
          ? e.message
          : describeError(e.code, fallbackMessage: e.message).message;
    } on LocationException catch (e) {
      return describeError(e.code, fallbackMessage: e.message).message;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Dời tâm về chỗ giảng viên đang đứng (khi mở buổi ở nơi khác rồi mới vào lớp).
  Future<String?> recenterHere() => _run(() async {
        final fix = await _location.current();
        fence = await _attendance.updateGeofence(sessionId, anchor: fix);
      });

  Future<String?> useRoomCenter() => _run(() async {
        fence = await _attendance.updateGeofence(sessionId, useRoom: true);
      });

  /// Kéo thanh trượt: chỉ đổi màu trên máy.
  void previewRadius(double value) {
    _draftRadius = Geo.clampRadius(value);
    notifyListeners();
  }

  /// Thả thanh trượt: gửi bán kính lên.
  Future<String?> commitRadius() async {
    final r = _draftRadius;
    if (r == null || r == fence?.radiusM) {
      _draftRadius = null;
      notifyListeners();
      return null;
    }
    final error = await _run(() async {
      fence = await _attendance.updateGeofence(sessionId, radiusM: r);
    });
    _draftRadius = null;
    if (!_disposed) notifyListeners();
    return error;
  }

  Future<String?> revoke(MapPoint p) {
    final s = session;
    if (s == null) return Future.value('Không tìm thấy buổi học.');
    return _run(() async {
      await _attendance.revoke(session: s, studentId: p.record.studentId, editor: lecturer);
    });
  }

  /// Hoàn tác việc gỡ: ghi lại có mặt (sửa tay).
  Future<String?> restore(MapPoint p) {
    final s = session;
    final student = _roster.where((u) => u.id == p.record.studentId).firstOrNull;
    if (s == null || student == null) return Future.value('Không tìm thấy sinh viên.');
    return _run(() async {
      await _attendance.markManual(
        session: s,
        student: student,
        status: AttendanceStatus.present,
        editor: lecturer,
      );
    });
  }

  String studentCode(String studentId) =>
      _roster.where((u) => u.id == studentId).firstOrNull?.code ?? '';

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _attendance.changes.removeListener(_reloadFence);
    super.dispose();
  }
}
