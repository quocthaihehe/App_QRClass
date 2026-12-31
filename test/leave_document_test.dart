import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qrclass/Components/Common/AppButton.dart';
import 'package:qrclass/Components/Common/NavScrollListener.dart';
import 'package:qrclass/Models/LeaveModel.dart';
import 'package:qrclass/Models/PaperInfoModel.dart';
import 'package:qrclass/Models/TeachingLeaveModel.dart';
import 'package:qrclass/Models/UserModel.dart';
import 'package:qrclass/Repository/AppRepositories.dart';
import 'package:qrclass/Services/Leave/LeaveDocumentService.dart';
import 'package:qrclass/Services/Leave/LeaveService.dart';
import 'package:qrclass/Services/Leave/TeachingLeaveService.dart';
import 'package:qrclass/Services/Schedule/ScheduleService.dart';
import 'package:qrclass/Utils/Format.dart';
import 'package:qrclass/Utils/Theme/AppPalettes.dart';
import 'package:qrclass/Utils/Theme/AppTheme.dart';
import 'package:qrclass/Views/Leave/LeaveDocumentView.dart';
import 'package:qrclass/Views/Leave/LeaveView.dart';
import 'package:qrclass/Views/Leave/TeachingLeaveView.dart';

import 'support/mock_repositories.dart';
import 'support/mock_seed.dart';

/// Ghi lại file được in và chia sẻ thay vì mở bảng của Android
class FakeDocumentService extends LeaveDocumentService {
  List<String> actions = [];

  @override
  Future<void> printPdf(Uint8List bytes, String name) async => actions.add('in $name');

  @override
  Future<void> sharePdf(Uint8List bytes, String name) async => throw Exception('không có app nhận');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockServer server;
  late AppRepositories repositories;
  late FakeDocumentService documents;

  setUp(() {
    server = MockServer();
    repositories = server.createRepositories();
    documents = FakeDocumentService();
  });

  PaperInfoModel createInfo() {
    PaperInfoModel info = PaperInfoModel();
    info.className = '22DTHA1';
    info.phone = '0900000000';
    info.place = 'TP. Hồ Chí Minh';
    return info;
  }

  Future<void> addTeachingLeave(DateTime makeupStart) async {
    await repositories.teachingLeave
        .createLeave(server.session.id, 'Đi công tác theo phân công', makeupStart, 'A1-02.01', createInfo());
  }

  /// Đặt PDF_OUT để ghi file ra xem bằng mắt
  Future<void> save(String name, Uint8List bytes) async {
    String? folder = Platform.environment['PDF_OUT'];
    if (folder != null) await File('$folder/$name.pdf').writeAsBytes(bytes);
  }

  group('File PDF', () {
    test('đơn nghỉ học ở ba trạng thái đều gọn trong một trang', () async {
      await repositories.leave.createLeave(server.session.id, 'Em bị ốm phải đi khám', [], createInfo());
      LeaveModel leave = server.leaves.single;
      leave.sessionStart = DateTime(2027, 1, 5, 7, 30);
      for (LeaveStatus status in LeaveStatus.values) {
        leave.status = status;
        leave.reviewedAt = DateTime(2027, 1, 4);
        leave.note = 'Thiếu giấy khám';
        Uint8List bytes = await documents.createStudentPdf(leave);
        await save('sv-${status.name}', bytes);
        expect(String.fromCharCodes(bytes), contains('/Count 1'));
      }
    });

    test('bỏ trống phần tự điền và lý do dài 500 chữ vẫn tạo được', () async {
      await repositories.leave.createLeave(server.session.id, 'rất dài ' * 62, [], PaperInfoModel());
      Uint8List bytes = await documents.createStudentPdf(server.leaves.single);
      await save('sv-trong', bytes);
      expect(String.fromCharCodes(bytes), contains('/Count 1'));
    });

    test('đơn nghỉ dạy, buổi bù dài bằng buổi nghỉ', () async {
      await addTeachingLeave(DateTime(2027, 1, 9, 13));
      TeachingLeaveModel leave = server.teachingLeaves.single;
      expect(leave.makeupEnd, DateTime(2027, 1, 9, 15, 30));
      Uint8List bytes = await documents.createLecturerPdf(leave);
      await save('gv', bytes);
      expect(String.fromCharCodes(bytes), contains('/Count 1'));
    });
  });

  test('kiểm tra form nghỉ dạy trước khi gửi', () {
    TeachingLeaveService service = TeachingLeaveService(repositories.teachingLeave);
    DateTime later = DateTime.now().add(Duration(days: 3));
    DateTime past = DateTime.now().subtract(Duration(days: 1));
    expect(service.checkForm(null, 'Đi công tác', later, 'A1'), contains('chọn buổi dạy'));
    expect(service.checkForm(server.session, 'ốm', later, 'A1'), contains('5 ký tự'));
    expect(service.checkForm(server.session, 'Đi công tác', null, 'A1'), contains('ngày và giờ'));
    expect(service.checkForm(server.session, 'Đi công tác', past, 'A1'), contains('sau hiện tại'));
    expect(service.checkForm(server.session, 'Đi công tác', later, ' '), contains('phòng'));
    expect(service.checkForm(server.session, 'Đi công tác', later, 'A1'), '');
  });

  group('Màn hình', () {
    Widget createApp(UserModel user, {double scale = 1}) {
      server.user = user;
      GoRouter router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (context, state) => Scaffold(body: LeaveView(user: user))),
          GoRoute(path: '/teaching-leaves', builder: (context, state) => TeachingLeaveView()),
          GoRoute(
            path: '/teaching-leaves/:id/document',
            builder: (context, state) =>
                LeaveDocumentView(leaveId: state.pathParameters['id']!, isTeaching: true),
          ),
          GoRoute(
            path: '/leave-document/:id',
            builder: (context, state) => LeaveDocumentView(leaveId: state.pathParameters['id']!),
          ),
        ],
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (context) => NavVisibility()),
          Provider.value(value: ScheduleService(repositories.schedule, repositories.attendance)),
          Provider.value(value: LeaveService(repositories.leave)),
          Provider.value(value: TeachingLeaveService(repositories.teachingLeave)),
          Provider<LeaveDocumentService>.value(value: documents),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: buildAppTheme(AppPalettes.orange, Brightness.light),
          locale: Locale('vi'),
          supportedLocales: [Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
      );
    }

    /// Màn nhỏ có thanh trạng thái 24 và thanh điều hướng 48
    void useSmallScreen(WidgetTester tester) {
      tester.view.padding = FakeViewPadding(top: 24, bottom: 48);
      tester.view.physicalSize = Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Future<void> tapVisible(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('sinh viên gửi đơn, lần sau được điền sẵn thông tin', (tester) async {
      useSmallScreen(tester);
      await tester.pumpWidget(createApp(MockSeed.student, scale: 1.3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạo đơn'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text(server.session.courseName));
      await tester.enterText(find.widgetWithText(TextField, 'Lý do xin nghỉ'), 'Em bị ốm nặng');
      await tester.enterText(find.widgetWithText(TextField, 'Lớp'), '22DTHA1');
      await tester.ensureVisible(find.text('Gửi đơn'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BottomSheet)).dy, greaterThanOrEqualTo(24));
      expect(tester.getBottomLeft(find.widgetWithText(AppButton, 'Gửi đơn')).dy, lessThanOrEqualTo(592));
      await tester.tap(find.text('Gửi đơn'));
      await tester.pumpAndSettle();
      expect(server.leaves.single.className, '22DTHA1');
      expect(find.text('Xem và in đơn'), findsOneWidget);

      await tester.pump(Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Tạo đơn'));
      expect(find.widgetWithText(TextField, '22DTHA1'), findsOneWidget);
    });

    testWidgets('giảng viên tạo đơn nghỉ dạy trên màn hình nhỏ, chữ lớn', (tester) async {
      useSmallScreen(tester);
      await tester.pumpWidget(createApp(MockSeed.lecturer, scale: 1.3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đơn xin nghỉ dạy của tôi'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có đơn nào'), findsOneWidget);
      await tapVisible(tester, find.text('Tạo đơn'));

      await tapVisible(tester, find.text('Tạo đơn').last);
      expect(find.text('Hãy chọn buổi dạy muốn xin nghỉ.'), findsOneWidget);
      await tapVisible(tester, find.text(server.session.courseName));
      await tester.enterText(find.widgetWithText(TextField, 'Lý do xin nghỉ'), 'Đi công tác');
      await tester.enterText(find.widgetWithText(TextField, 'Phòng dạy bù'), 'A1-02.01');

      await tapVisible(tester, find.text('Ngày dạy bù'));
      expect(find.text('Chọn ngày dạy bù'), findsOneWidget);
      await tester.tap(find.byTooltip('Tháng sau'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Giờ bắt đầu'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('07:30'), findsOneWidget);

      await tapVisible(tester, find.text('Tạo đơn').last);
      TeachingLeaveModel leave = server.teachingLeaves.single;
      expect('${leave.makeupStart.day} ${hm(leave.makeupStart)}', '15 07:30');
      expect(find.text('Buổi dạy bù'), findsOneWidget);
      await tester.pump(Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('Xóa đơn'));
      await tester.tap(find.text('Xóa đơn').last);
      await tester.pumpAndSettle();
      expect(server.teachingLeaves, isEmpty);
      await tester.pump(Duration(seconds: 5));
    });

    testWidgets('màn xem đơn: mất mạng thì thử lại được, in và chia sẻ', (tester) async {
      useSmallScreen(tester);
      await addTeachingLeave(DateTime.now().add(Duration(days: 3)));
      await tester.pumpWidget(createApp(MockSeed.lecturer, scale: 1.3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đơn xin nghỉ dạy của tôi'));
      await tester.pumpAndSettle();
      server.offline = true;
      await tapVisible(tester, find.text('Xem và in đơn'));
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.text('In đơn'), findsNothing);

      server.offline = false;
      await tester.runAsync(() async {
        await tester.tap(find.text('Thử lại'));
        await Future<void>.delayed(Duration(seconds: 1));
      });
      await tester.pump();
      await tester.tap(find.text('In đơn'));
      expect(documents.actions.single, 'in don-xin-nghi-day-${dayParam(server.session.start)}');
      await tester.tap(find.text('Chia sẻ'));
      await tester.pump(Duration(milliseconds: 500));
      expect(find.textContaining('Chưa chia sẻ được'), findsOneWidget);
      await tester.pump(Duration(seconds: 5));
    });
  });
}
