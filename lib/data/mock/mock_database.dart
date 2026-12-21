import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/format.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/geofence.dart';
import '../models/leave_request.dart';
import '../models/surprise_check.dart';
import 'mock_seed.dart';

/// Kho dữ liệu giả, lưu JSON vào SharedPreferences. Mọi thay đổi đều gọi [commit]
/// để lưu lại và báo cho các ViewModel đang lắng nghe tải lại dữ liệu.
class MockDatabase extends ChangeNotifier {
  MockDatabase._(this._prefs);

  static const _key = 'qrclass.mock.v1';

  /// Tọa độ khuôn viên trường, dùng làm tọa độ phòng học ở bản Mock.
  static const double fakeLat = 10.8016;
  static const double fakeLng = 106.7147;
  static const int roomRadiusM = 80;

  static const Geofence roomFence = Geofence(
    lat: fakeLat,
    lng: fakeLng,
    accuracyM: null,
    source: AnchorSource.room,
    radiusM: roomRadiusM,
  );

  final SharedPreferences _prefs;

  String? currentUserId;
  final Set<String> openSessions = <String>{};
  final Set<String> faceUsers = <String>{};
  final List<AttendanceRecord> attendance = <AttendanceRecord>[];
  final List<LeaveRequest> leaves = <LeaveRequest>[];
  final List<SurpriseCheck> surpriseChecks = <SurpriseCheck>[];

  /// Tâm và bán kính của từng buổi đã mở.
  final Map<String, Geofence> fences = <String, Geofence>{};

  static MockDatabase open(SharedPreferences prefs) {
    final db = MockDatabase._(prefs);
    db._load();
    return db;
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        currentUserId = m['currentUserId'] as String?;
        openSessions
          ..clear()
          ..addAll((m['open'] as List).cast<String>());
        faceUsers
          ..clear()
          ..addAll((m['face'] as List).cast<String>());
        attendance
          ..clear()
          ..addAll((m['attendance'] as List)
              .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>)));
        leaves
          ..clear()
          ..addAll((m['leaves'] as List)
              .map((e) => LeaveRequest.fromJson(e as Map<String, dynamic>)));
        surpriseChecks
          ..clear()
          ..addAll(((m['surpriseChecks'] as List?) ?? const [])
              .map((e) => SurpriseCheck.fromJson(e as Map<String, dynamic>)));
        fences
          ..clear()
          ..addAll(((m['fences'] as Map?) ?? const {}).map(
            (k, v) => MapEntry(k as String, Geofence.fromJson((v as Map).cast<String, dynamic>())),
          ));
        return;
      } catch (_) {
        // Dữ liệu cũ hỏng hoặc khác định dạng: dựng lại từ đầu.
      }
    }
    _seed();
    _persist();
  }

  void _seed() {
    currentUserId = null;
    openSessions.clear();
    faceUsers.clear();
    attendance.clear();
    leaves.clear();
    surpriseChecks.clear();
    fences.clear();

    final now = DateTime.now();
    final today = dateOnly(now);
    var n = 0;
    for (var back = 14; back >= 1; back--) {
      final day = addDays(today, -back);
      for (final s in MockSeed.forDay(day, now)) {
        var i = 0;
        for (final st in MockSeed.roster) {
          i++;
          n++;
          final isMe = st.id == MockSeed.student.id;
          final skip = isMe ? (n % 7 == 0) : ((i * 5 + s.start.day) % 6 == 0);
          if (skip) continue;
          final late = n % 9 == 0;
          attendance.add(AttendanceRecord(
            id: 'seed$n',
            sessionId: s.id,
            studentId: st.id,
            studentName: st.name,
            courseCode: s.courseCode,
            courseName: s.courseName,
            room: s.room,
            sessionStart: s.start,
            checkedAt: s.start.add(Duration(minutes: late ? 18 : 3 + (i % 6))),
            status: late ? AttendanceStatus.late : AttendanceStatus.present,
            manual: false,
            // Rải quanh phòng học trong khoảng 40 m.
            lat: fakeLat + ((i * 7) % 9 - 4) * 0.00008,
            lng: fakeLng + ((i * 5) % 9 - 4) * 0.00008,
            accuracyM: 8.0 + i % 12,
          ));
        }
      }
    }

    // Hai đơn nghỉ phép mẫu của sinh viên: một đã duyệt (buổi đã qua), một đang chờ (buổi sắp tới).
    final past = _firstSession(const [-3, -4, -5, -6, -7], now);
    if (past != null) {
      leaves.add(LeaveRequest(
        id: 'seed-leave-1',
        studentId: MockSeed.student.id,
        studentName: MockSeed.student.name,
        lecturerId: past.lecturerId,
        sessionId: past.id,
        courseName: past.courseName,
        sessionStart: past.start,
        reason: 'Đi khám bệnh theo lịch hẹn từ trước.',
        status: LeaveStatus.approved,
        createdAt: past.start.subtract(const Duration(days: 1)),
        reviewedAt: past.start.subtract(const Duration(hours: 20)),
        note: 'Đã nhận, nhớ xem lại phần bài giảng.',
      ));
    }
    final next = _firstSession(const [1, 2, 3, 4, 5, 6, 7], now);
    if (next != null) {
      leaves.add(LeaveRequest(
        id: 'seed-leave-2',
        studentId: MockSeed.student.id,
        studentName: MockSeed.student.name,
        lecturerId: next.lecturerId,
        sessionId: next.id,
        courseName: next.courseName,
        sessionStart: next.start,
        reason: 'Trùng lịch thi giữa kỳ của môn khác.',
        status: LeaveStatus.pending,
        createdAt: now.subtract(const Duration(hours: 3)),
      ));
    }
  }

  ClassSession? _firstSession(List<int> offsets, DateTime now) {
    final today = dateOnly(now);
    for (final o in offsets) {
      final list = MockSeed.forDay(addDays(today, o), now);
      if (list.isNotEmpty) return list.first;
    }
    return null;
  }

  void _persist() {
    _prefs.setString(
      _key,
      jsonEncode({
        'currentUserId': currentUserId,
        'open': openSessions.toList(),
        'face': faceUsers.toList(),
        'attendance': attendance.map((e) => e.toJson()).toList(),
        'leaves': leaves.map((e) => e.toJson()).toList(),
        'surpriseChecks': surpriseChecks.map((e) => e.toJson()).toList(),
        'fences': fences.map((k, v) => MapEntry(k, v.toJson())),
      }),
    );
  }

  /// Lưu và báo cho người nghe.
  void commit() {
    _persist();
    notifyListeners();
  }

  /// Xoá mọi thay đổi, dựng lại dữ liệu mẫu ban đầu (đồng thời đăng xuất).
  void reset() {
    _seed();
    commit();
  }
}
