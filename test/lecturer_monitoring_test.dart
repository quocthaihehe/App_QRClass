import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:qrclass/core/config/app_config.dart';
import 'package:qrclass/core/network/network_status.dart';
import 'package:qrclass/core/theme/app_palettes.dart';
import 'package:qrclass/core/theme/app_theme.dart';
import 'support/mock_app.dart';
import 'support/mock_database.dart';
import 'support/mock_repositories.dart';
import 'support/mock_seed.dart';
import 'package:qrclass/data/models/attendance_record.dart';
import 'package:qrclass/data/models/class_session.dart';
import 'package:qrclass/data/models/surprise_check.dart';
import 'package:qrclass/data/repositories/repositories.dart';
import 'package:qrclass/features/face/face_capture.dart';
import 'package:qrclass/features/session_qr/view/attendees_screen.dart';
import 'package:qrclass/features/session_qr/viewmodel/attendees_viewmodel.dart';
import 'package:qrclass/features/surprise/view/surprise_verify_screen.dart';

ClassSession _testSession() {
  final now = DateTime.now();
  return ClassSession(
    id: 'MOB301-20261211-0900',
    courseCode: 'MOB301',
    courseName: 'Lập trình thiết bị di động',
    room: 'A2-05.03',
    lecturerId: MockSeed.lecturer.id,
    lecturerName: MockSeed.lecturer.name,
    start: now.subtract(const Duration(minutes: 5)),
    end: now.add(const Duration(minutes: 85)),
  );
}

void main() {
  late SharedPreferences prefs;
  late MockDatabase db;
  late MockAttendanceRepository attendanceRepo;
  late MockSurpriseCheckRepository surpriseRepo;
  late MockScheduleRepository scheduleRepo;
  late MockFaceRepository faceRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = MockDatabase.open(prefs);
    attendanceRepo = MockAttendanceRepository(db);
    surpriseRepo = MockSurpriseCheckRepository(db);
    scheduleRepo = MockScheduleRepository(db);
    faceRepo = MockFaceRepository(db);
  });

  group('4.1 Bảng điểm danh trực tiếp (Stream / WebSocket)', () {
    test('watchSession phát danh sách ban đầu và tự cập nhật khi có lượt quét mới', () async {
      final session = _testSession();
      await attendanceRepo.setOpen(session.id, true);

      final emissions = <List<AttendanceRecord>>[];
      final sub = attendanceRepo.watchSession(session.id).listen(emissions.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(emissions.length, 1);
      expect(emissions.first, isEmpty);

      await attendanceRepo.checkIn(
        student: MockSeed.student,
        pass: CheckInPass(
          ticket: 'luot-1',
          session: session,
          expiresAt: DateTime.now().add(const Duration(seconds: 60)),
        ),
        face: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(emissions.length, 2);
      expect(emissions.last.length, 1);
      expect(emissions.last.first.studentId, MockSeed.student.id);
      expect(emissions.last.first.status, AttendanceStatus.present);

      await sub.cancel();
    });

    test('AttendeesViewModel lọc theo trạng thái và đếm chính xác', () async {
      final session = _testSession();
      await attendanceRepo.markManual(
        session: session,
        student: MockSeed.student,
        status: AttendanceStatus.present,
        editor: MockSeed.lecturer,
      );
      await attendanceRepo.markManual(
        session: session,
        student: MockSeed.classmates.first,
        status: AttendanceStatus.excused,
        editor: MockSeed.lecturer,
      );

      final vm = AttendeesViewModel(
        sessionId: session.id,
        lecturer: MockSeed.lecturer,
        schedule: scheduleRepo,
        attendance: attendanceRepo,
        surpriseChecks: surpriseRepo,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(vm.onTimeCount, 1);
      expect(vm.excusedCount, 1);
      expect(vm.attendedCount, 1);
      expect(vm.absentCount, MockSeed.roster.length - 2);

      vm.setFilter(AttendeeFilter.excused);
      expect(vm.filteredRows.length, 1);
      expect(vm.filteredRows.first.student.id, MockSeed.classmates.first.id);

      vm.dispose();
    });
  });

  group('4.2 Sửa trạng thái nhanh & lưu lịch sử người sửa', () {
    test('đổi trạng thái Có mặt / Vắng / Có phép ghi nhận người sửa, thời điểm và lưu bền vững', () async {
      final session = _testSession();
      final target = MockSeed.student;

      final rec1 = await attendanceRepo.markManual(
        session: session,
        student: target,
        status: AttendanceStatus.excused,
        editor: MockSeed.lecturer,
      );
      expect(rec1.status, AttendanceStatus.excused);
      expect(rec1.manual, isTrue);
      expect(rec1.editedById, MockSeed.lecturer.id);
      expect(rec1.editedByName, MockSeed.lecturer.name);
      expect(rec1.editedAt, isNotNull);

      final rec2 = await attendanceRepo.markManual(
        session: session,
        student: target,
        status: AttendanceStatus.absent,
        editor: MockSeed.lecturer,
      );
      expect(rec2.status, AttendanceStatus.absent);
      expect(rec2.editedByName, MockSeed.lecturer.name);

      // Mở lại database từ SharedPreferences để kiểm tra persistence.
      final reopened = MockDatabase.open(prefs);
      final persisted = reopened.attendance.firstWhere(
        (r) => r.sessionId == session.id && r.studentId == target.id,
      );
      expect(persisted.status, AttendanceStatus.absent);
      expect(persisted.editedByName, MockSeed.lecturer.name);
      expect(persisted.editedAt, isNotNull);
    });
  });

  group('4.3 Điểm danh bất ngờ (60 giây)', () {
    test('giảng viên gửi điểm danh bất ngờ, sinh viên xác thực mặt trong 60s thành công', () async {
      final session = _testSession();
      final emitted = <SurpriseCheck?>[];
      final sub = surpriseRepo.watchSessionCheck(session.id).listen(emitted.add);

      await faceRepo.register(MockSeed.student.id, const []);
      final check = await surpriseRepo.trigger(
        session: session,
        lecturer: MockSeed.lecturer,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(check.isActive(DateTime.now()), isTrue);
      expect(check.secondsLeft(DateTime.now()), inInclusiveRange(58, 60));

      final updated = await surpriseRepo.submitVerification(
        checkId: check.id,
        student: MockSeed.student,
        face: const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(updated.hasVerified(MockSeed.student.id), isTrue);
      expect(emitted.last?.hasVerified(MockSeed.student.id), isTrue);

      await sub.cancel();
    });

    test('xác thực sau khi hết 60 giây bị từ chối', () async {
      final session = _testSession();
      final check = await surpriseRepo.trigger(
        session: session,
        lecturer: MockSeed.lecturer,
        durationSeconds: 0,
      );

      expect(
        () => surpriseRepo.submitVerification(
          checkId: check.id,
          student: MockSeed.student,
          face: const [],
        ),
        throwsA(isA<AttendanceException>()),
      );
    });
  });

  group('Widget tests cho màn Giảng viên & Sinh viên', () {
    Widget wrap(Widget child) {
      return MultiProvider(
        providers: [
          Provider<AppConfig>.value(value: const AppConfig(apiBaseUrl: 'http://test')),
          ChangeNotifierProvider<NetworkStatus>(create: (_) => NetworkStatus.alwaysOnline()),
          Provider<ScheduleRepository>.value(value: scheduleRepo),
          Provider<AttendanceRepository>.value(value: attendanceRepo),
          Provider<SurpriseCheckRepository>.value(value: surpriseRepo),
          Provider<FaceRepository>.value(value: faceRepo),
          Provider<FaceCapture>.value(value: const MockFaceCapture()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppPalettes.orange, Brightness.light),
          home: child,
        ),
      );
    }

    testWidgets('AttendeesScreen mở sheet sửa nhanh Có mặt / Vắng / Có phép', (tester) async {
      final session = _testSession();
      await tester.pumpWidget(
        wrap(AttendeesScreen(sessionId: session.id, lecturer: MockSeed.lecturer)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bảng điểm danh trực tiếp'), findsOneWidget);
      expect(find.text(MockSeed.student.name), findsOneWidget);

      await tester.tap(find.text(MockSeed.student.name));
      await tester.pumpAndSettle();

      expect(find.text('Chạm để đổi trạng thái'), findsOneWidget);
      expect(find.text('Có phép'), findsWidgets);

      await tester.tap(find.text('Có phép').last);
      await tester.pumpAndSettle();

      final list = await attendanceRepo.forSession(session.id);
      final edited = list.firstWhere((r) => r.studentId == MockSeed.student.id);
      expect(edited.status, AttendanceStatus.excused);
      expect(edited.editedByName, MockSeed.lecturer.name);
      expect(find.textContaining('Sửa bởi ${MockSeed.lecturer.name}'), findsOneWidget);
    });

    testWidgets('SurpriseVerifyScreen cho phép sinh viên xác thực khuôn mặt trong 60s',
        (tester) async {
      final session = _testSession();
      await faceRepo.register(MockSeed.student.id, const []);
      final check = await surpriseRepo.trigger(
        session: session,
        lecturer: MockSeed.lecturer,
      );

      await tester.pumpWidget(
        wrap(SurpriseVerifyScreen(checkId: check.id, user: MockSeed.student)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Điểm danh bất ngờ'), findsOneWidget);
      expect(find.text('Xác thực khuôn mặt ngay'), findsOneWidget);

      await tester.tap(find.text('Xác thực khuôn mặt ngay'));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      expect(find.text('Đã xác thực khuôn mặt'), findsOneWidget);
      final reloaded = await surpriseRepo.byId(check.id);
      expect(reloaded?.hasVerified(MockSeed.student.id), isTrue);
    });
  });
}
