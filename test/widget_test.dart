import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/core/utils/format.dart';
import 'package:qrclass/core/utils/qr_timer.dart';
import 'package:qrclass/data/mock/mock_seed.dart';
import 'package:qrclass/data/models/attendance_record.dart';

/// Kiểm thử các phần tính toán, không cần máy chủ.
/// Mã QR và điểm danh được kiểm thử ở backend (ServerApiTest.java).
void main() {
  test('mã QR đổi sau mỗi 60 giây', () {
    final start = DateTime.fromMillisecondsSinceEpoch(1700000040 * 1000); // đầu một phút
    final sameMinute = start.add(const Duration(seconds: 59));
    final nextMinute = start.add(const Duration(seconds: 60));
    expect(qrSlot(sameMinute), qrSlot(start));
    expect(qrSlot(nextMinute), qrSlot(start) + 1);
    expect(qrSecondsLeft(start), 60);
    expect(qrSecondsLeft(sameMinute), 1);
  });

  test('đến sau quá 15 phút là đi trễ', () {
    final session = MockSeed.fromId('MOB301-20261228-0700')!;
    AttendanceRecord arrive(int minutes) => AttendanceRecord(
          studentId: 'sv1',
          session: session,
          checkedAt: session.start.add(Duration(minutes: minutes)),
        );
    expect(arrive(15).isLate, false);
    expect(arrive(16).isLate, true);
  });

  test('dựng lại đúng buổi học từ mã', () {
    final session = MockSeed.fromId('DBS301-20261230-0700')!; // 30/12/2026 là thứ tư
    expect(session.lecturerId, 'gv2');
    expect(hm(session.end), '09:30');
    expect(MockSeed.fromId('mã linh tinh'), isNull);
  });

  test('hôm nay luôn có một buổi đang diễn ra để thử điểm danh', () {
    final now = DateTime(2026, 12, 27, 20, 15); // chủ nhật, không có trong thời khóa biểu
    final sessions = MockSeed.forDay(now, now);
    expect(sessions.where((s) => s.isOngoing(now)).length, 1);
  });

  test('tính đúng ngày thứ hai của tuần', () {
    expect(mondayOf(DateTime(2027, 1, 2)), DateTime(2026, 12, 28));
  });
}
