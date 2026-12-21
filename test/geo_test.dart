import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:qrclass/core/errors/app_error.dart';
import 'package:qrclass/core/location/geo.dart';
import 'package:qrclass/core/location/location_service.dart';
import 'package:qrclass/data/mock/mock_database.dart';
import 'package:qrclass/data/mock/mock_repositories.dart';
import 'package:qrclass/data/mock/mock_seed.dart';
import 'package:qrclass/data/models/attendance_record.dart';
import 'package:qrclass/data/models/class_session.dart';
import 'package:qrclass/data/models/geofence.dart';
import 'package:qrclass/data/models/qr_token.dart';
import 'package:qrclass/data/repositories/repositories.dart';

/// Cách tâm [meters] mét về phía bắc.
LocationFix _fixAt(double lat, double lng, double meters, {double acc = 10, bool mock = false}) =>
    LocationFix(lat: lat + meters / 111195, lng: lng, accuracyM: acc, isMock: mock, at: DateTime.now());

void main() {
  group('Geo (cùng quy tắc với server)', () {
    test('khoảng cách haversine', () {
      expect(Geo.distanceM(10.8, 106.7, 10.801, 106.7), closeTo(111.2, 0.5));
    });

    test('cộng sai số của sinh viên vào bán kính, tối đa 30 m', () {
      GeoZone zone(double m, double acc, {bool mock = false}) => Geo.classify(
            lat: 10.8 + m / 111195,
            lng: 106.7,
            accuracyM: acc,
            isMock: mock,
            fenceLat: 10.8,
            fenceLng: 106.7,
            radiusM: 50,
          ).zone;
      expect(zone(70, 25), GeoZone.inside);
      expect(zone(90, 500), GeoZone.outside);
      expect(zone(5, 5, mock: true), GeoZone.mock);
    });
  });

  group('Bản Mock: tâm, gắn cờ, gỡ điểm danh', () {
    late MockAttendanceRepository repo;
    late ClassSession session;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final db = MockDatabase.open(await SharedPreferences.getInstance());
      repo = MockAttendanceRepository(db);
      final now = DateTime.now();
      session = ClassSession(
        id: 'MOB301-TEST',
        courseCode: 'MOB301',
        courseName: 'Lập trình thiết bị di động',
        room: 'A2-05.03',
        lecturerId: MockSeed.lecturer.id,
        lecturerName: MockSeed.lecturer.name,
        start: now.subtract(const Duration(minutes: 5)),
        end: now.add(const Duration(hours: 1)),
      );
    });

    Future<AttendanceRecord> scan(LocationFix fix) => repo.checkIn(
          student: MockSeed.student,
          session: session,
          token: QrTokenService.issue(session.id, DateTime.now()),
          location: fix,
        );

    test('vị trí giảng viên chính xác thì làm tâm, sai số lớn thì dùng phòng học', () async {
      await repo.setOpen(session.id, true, anchor: _fixAt(10.9, 106.8, 0, acc: 200));
      expect((await repo.geofence(session.id))!.source, AnchorSource.room);
      await repo.setOpen(session.id, true, anchor: _fixAt(10.9, 106.8, 0, acc: 12));
      final f = (await repo.geofence(session.id))!;
      expect(f.source, AnchorSource.lecturer);
      expect(f.lat, 10.9);
    });

    test('ngoài vòng vẫn ghi nhận, gắn cờ; gỡ xong không tự quét lại được', () async {
      await repo.setOpen(session.id, true, anchor: _fixAt(10.9, 106.8, 0, acc: 10));
      final rec = await scan(_fixAt(10.9, 106.8, 250));
      expect(rec.isAttended, isTrue);
      expect(rec.zone, GeoZone.outside);
      expect(rec.distanceM, closeTo(250, 2));

      final revoked = await repo.revoke(
        session: session,
        studentId: MockSeed.student.id,
        editor: MockSeed.lecturer,
      );
      expect(revoked.status, AttendanceStatus.absent);
      expect(revoked.revoked, isTrue);

      await expectLater(
        scan(_fixAt(10.9, 106.8, 5)),
        throwsA(isA<AttendanceException>()
            .having((e) => e.code, 'code', ErrorCodes.checkinRevoked)),
      );
    });

    test('dời tâm thì khoảng cách tính lại', () async {
      await repo.setOpen(session.id, true, anchor: _fixAt(10.9, 106.8, 0, acc: 10));
      await scan(_fixAt(10.9, 106.8, 250));
      await repo.updateGeofence(session.id, anchor: _fixAt(10.9, 106.8, 250, acc: 8));
      final list = await repo.forSession(session.id);
      expect(list.single.zone, GeoZone.inside);
      expect(list.single.distanceM, lessThan(3));
    });
  });
}
