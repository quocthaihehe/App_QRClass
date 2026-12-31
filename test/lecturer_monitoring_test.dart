import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qrclass/Components/Face/FaceCapture.dart';
import 'package:qrclass/Models/AttendanceModel.dart';
import 'package:qrclass/Repository/AppRepositories.dart';
import 'package:qrclass/Services/Attendance/AttendeesService.dart';
import 'package:qrclass/Services/Attendance/SurpriseVerifyService.dart';
import 'package:qrclass/Models/PaperInfoModel.dart';
import 'package:qrclass/Services/Leave/LeaveService.dart';
import 'package:qrclass/Services/Schedule/HistoryService.dart';
import 'package:qrclass/Utils/Theme/AppPalettes.dart';
import 'package:qrclass/Utils/Theme/AppTheme.dart';
import 'package:qrclass/Views/Attendance/AttendeesView.dart';
import 'package:qrclass/Views/Attendance/SurpriseVerifyView.dart';
import 'package:qrclass/Views/Leave/LeaveView.dart';
import 'package:qrclass/Views/Schedule/HistoryView.dart';

import 'support/mock_face_capture.dart';
import 'support/mock_repositories.dart';
import 'support/mock_seed.dart';

void main() {
  late MockServer server;
  late AppRepositories repositories;
  late MockAttendanceRepository attendance;

  setUp(() {
    server = MockServer();
    server.user = MockSeed.lecturer;
    repositories = server.createRepositories();
    attendance = repositories.attendance as MockAttendanceRepository;
  });

  AttendeesService createAttendees() => AttendeesService(
        sessionId: server.session.id,
        scheduleRepository: repositories.schedule,
        attendanceRepository: repositories.attendance,
        surpriseRepository: repositories.surprise,
      );

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

  group('Bảng điểm danh trực tiếp', () {
    test('có lượt quét mới thì bảng tự cập nhật và tô viền sinh viên đó', () async {
      final service = createAttendees();
      await settle();
      expect(service.rows.length, MockSeed.roster.length);
      expect(service.attendedCount, 0);

      attendance.record(MockSeed.student, AttendanceStatus.present);
      await settle();
      expect(service.attendedCount, 1);
      expect(service.rows.first.isJustArrived, isTrue);
      service.dispose();
    });

    test('danh sách tải lần đầu thì không tô viền, người quét sau đó mới tô', () async {
      // Đã quét từ trước, server gửi danh sách qua WebSocket trước khi app tải xong
      attendance.record(MockSeed.student, AttendanceStatus.present);
      final service = createAttendees();
      await settle();
      expect(service.attendedCount, 1);
      expect(service.rows.first.isJustArrived, isFalse);

      attendance.record(MockSeed.classmates.first, AttendanceStatus.present);
      await settle();
      expect(service.rows[1].isJustArrived, isTrue);
      service.dispose();
    });

    test('lọc theo trạng thái và đếm chính xác', () async {
      attendance.record(MockSeed.student, AttendanceStatus.present);
      attendance.record(MockSeed.classmates.first, AttendanceStatus.excused, manual: true);
      final service = createAttendees();
      await settle();
      expect(service.count(AttendanceStatus.present), 1);
      expect(service.count(AttendanceStatus.excused), 1);
      expect(service.count(AttendanceStatus.absent), MockSeed.roster.length - 2);
      expect(service.attendedCount, 1);

      service.setFilter(AttendanceStatus.excused);
      expect(service.filteredRows.single.student.id, MockSeed.classmates.first.id);
      service.setFilter(null);
      expect(service.filteredRows.length, MockSeed.roster.length);
      service.dispose();
    });

    test('sửa tay thì ghi lại người sửa, mất mạng thì báo lỗi và giữ bảng cũ', () async {
      final service = createAttendees();
      await settle();
      expect(await service.setStatus(MockSeed.student, AttendanceStatus.excused), '');
      expect(service.rows.first.status, AttendanceStatus.excused);
      expect(service.rows.first.record!.editedByName, MockSeed.lecturer.name);

      server.offline = true;
      expect(await service.sendSurpriseCheck(), 'Không có kết nối mạng');
      await service.load();
      expect(service.hasData, isTrue);
      expect(service.loadError, 'Không có kết nối mạng');
      expect(service.rows.length, MockSeed.roster.length);
      service.dispose();
    });
  });

  group('Điểm danh bất ngờ 60 giây', () {
    test('sinh viên xác thực thì giảng viên thấy ngay', () async {
      final lecturer = createAttendees();
      await settle();
      await lecturer.sendSurpriseCheck();
      expect(lecturer.isSurpriseActive, isTrue);
      expect(lecturer.surpriseLeft.value, inInclusiveRange(58, 60));

      server.user = MockSeed.student;
      server.faceUsers.add(MockSeed.student.id);
      final student = SurpriseVerifyService(
        checkId: lecturer.surpriseCheck!.id,
        user: MockSeed.student,
        surpriseRepository: repositories.surprise,
        faceRepository: repositories.face,
        captureFace: (limit) async => [1],
      );
      await settle();
      expect(student.phase, SurpriseVerifyPhase.ready);
      await student.verify();
      expect(student.phase, SurpriseVerifyPhase.success);
      await settle();
      expect(lecturer.surpriseCheck!.verifiedCount, 1);
      expect(lecturer.rows.first.isVerified, isTrue);
      student.dispose();
      lecturer.dispose();
    });

    test('hết giờ thì không xác thực được, chưa có khuôn mặt thì nhắc đăng ký', () async {
      server.user = MockSeed.student;
      final check = (await repositories.surprise.createCheck(server.session.id)).data!;
      final student = SurpriseVerifyService(
        checkId: check.id,
        user: MockSeed.student,
        surpriseRepository: repositories.surprise,
        faceRepository: repositories.face,
        captureFace: (limit) async => null,
      );
      await settle();
      await student.verify();
      expect(student.phase, SurpriseVerifyPhase.needFace);
      student.dismissNeedFace();
      expect(student.phase, SurpriseVerifyPhase.ready);

      check.expiresAt = DateTime.now();
      await student.verify();
      expect(student.phase, SurpriseVerifyPhase.expired);
      student.dispose();
    });
  });

  group('Màn hình', () {
    Widget wrap(Widget child) {
      return MultiProvider(
        providers: [
          Provider.value(value: repositories.schedule),
          Provider.value(value: repositories.attendance),
          Provider.value(value: repositories.surprise),
          Provider.value(value: repositories.face),
          Provider.value(value: LeaveService(repositories.leave)),
          Provider.value(value: HistoryService(repositories.attendance)),
          Provider<FaceCapture>.value(value: const MockFaceCapture()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(AppPalettes.orange, Brightness.light),
          home: Scaffold(body: child),
        ),
      );
    }

    testWidgets('bấm vào sinh viên để sửa trạng thái', (tester) async {
      await tester.pumpWidget(wrap(AttendeesView(sessionId: server.session.id)));
      await tester.pumpAndSettle();
      expect(find.text('Bảng điểm danh trực tiếp'), findsOneWidget);

      await tester.scrollUntilVisible(find.text(MockSeed.student.name), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(MockSeed.student.name));
      await tester.pumpAndSettle();
      expect(find.text('Chạm để đổi trạng thái'), findsOneWidget);
      await tester.tap(find.text('Có phép').last);
      await tester.pumpAndSettle();
      expect(server.records.single.status, AttendanceStatus.excused);
      expect(find.textContaining('Sửa bởi ${MockSeed.lecturer.name}'), findsOneWidget);
    });

    testWidgets('sinh viên xác thực khuôn mặt trong 60 giây', (tester) async {
      server.user = MockSeed.student;
      server.faceUsers.add(MockSeed.student.id);
      final check = (await repositories.surprise.createCheck(server.session.id)).data!;
      await tester.pumpWidget(wrap(SurpriseVerifyView(checkId: check.id, user: MockSeed.student)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác thực khuôn mặt ngay'));
      await tester.pumpAndSettle();
      expect(find.text('Đã xác thực khuôn mặt'), findsOneWidget);
    });

    testWidgets('lịch sử: mất mạng thì báo lỗi, có mạng lại thì hiện từng buổi', (tester) async {
      server.user = MockSeed.student;
      attendance.record(MockSeed.student, AttendanceStatus.late);
      server.offline = true;
      await tester.pumpWidget(wrap(HistoryView()));
      await tester.pumpAndSettle();
      expect(find.text('Chưa tải được dữ liệu'), findsOneWidget);

      server.offline = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text(server.session.courseName), findsOneWidget);
      expect(find.text('Trễ'), findsOneWidget);
    });

    testWidgets('giảng viên duyệt đơn thì đơn chuyển sang mục đã xử lý', (tester) async {
      await repositories.leave.createLeave(server.session.id, 'Bị ốm nặng', [], PaperInfoModel());
      await tester.pumpWidget(wrap(LeaveView(user: MockSeed.lecturer)));
      await tester.pumpAndSettle();
      expect(find.text('Chờ duyệt (1)'), findsOneWidget);
      await tester.tap(find.text('Duyệt'));
      await tester.pumpAndSettle();
      expect(find.text('Chờ duyệt (0)'), findsOneWidget);
      expect(find.text('Không còn đơn chờ duyệt'), findsOneWidget);
      await tester.tap(find.text('Đã xử lý'));
      await tester.pumpAndSettle();
      expect(find.text('Đã duyệt'), findsOneWidget);
    });
  });
}
