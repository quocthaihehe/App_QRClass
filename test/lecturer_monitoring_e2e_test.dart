import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:qrclass/app/app.dart';
import 'package:qrclass/core/theme/theme_controller.dart';
import 'package:qrclass/core/widgets/nav_icons.dart';
import 'package:qrclass/data/mock/mock_database.dart';
import 'package:qrclass/data/mock/mock_seed.dart';
import 'package:qrclass/features/profile/view/profile_screen.dart';
import 'package:qrclass/features/session_qr/view/attendees_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'Luồng đầy đủ: Giảng viên mở lớp -> Điểm danh trực tiếp -> Sửa nhanh -> Gửi điểm danh bất ngờ 60s -> Sinh viên xác thực mặt',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = MockDatabase.open(prefs);
    final theme = ThemeController(prefs);

    await tester.pumpWidget(QRClassApp(db: db, theme: theme));
    await tester.pumpAndSettle();

    // 1. Đăng nhập tài khoản Giảng viên mẫu.
    expect(find.text('Giảng viên'), findsOneWidget);
    await tester.tap(find.text('Giảng viên'));
    await tester.pump();
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();

    // Trang chủ giảng viên hiển thị tên Nguyễn Văn An ("Chào An").
    expect(find.text('Chào An'), findsOneWidget);

    // 2. Mở tab QR của giảng viên (nút QR ở giữa thanh điều hướng).
    await tester.tap(
      find.byWidgetPredicate((w) => w is NavIcon && w.kind == NavIconKind.qr),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mã điểm danh'), findsOneWidget);

    // Mở điểm danh QR nếu đang đóng.
    if (find.text('Mở điểm danh').evaluate().isNotEmpty) {
      await tester.tap(find.text('Mở điểm danh'));
      await tester.pumpAndSettle();
      // Mở xong app báo tâm điểm danh bằng thông báo nổi (2,4 giây), che nút "Bảng trực tiếp".
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }

    // 3. Mở Bảng điểm danh trực tiếp.
    await tester.tap(find.text('Bảng trực tiếp'));
    await tester.pumpAndSettle();
    expect(find.text('Bảng điểm danh trực tiếp'), findsOneWidget);

    final attendeesScrollable = find
        .descendant(
          of: find.byType(AttendeesScreen),
          matching: find.byType(Scrollable),
        )
        .first;

    // Giả lập 1 lượt quét mới qua luồng trực tiếp.
    await tester.scrollUntilVisible(
      find.text('Giả lập 1 sinh viên quét (WebSocket)'),
      300,
      scrollable: attendeesScrollable,
    );
    await tester.ensureVisible(find.text('Giả lập 1 sinh viên quét (WebSocket)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Giả lập 1 sinh viên quét (WebSocket)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('vừa điểm danh'), findsOneWidget);

    // Cuộn lên lại đầu danh sách để sửa trạng thái cho sinh viên đầu tiên (Nguyễn Quốc Thái).
    await tester.scrollUntilVisible(
      find.text(MockSeed.student.name),
      -300,
      scrollable: attendeesScrollable,
    );
    await tester.ensureVisible(find.text(MockSeed.student.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MockSeed.student.name));
    await tester.pumpAndSettle();
    expect(find.text('Chạm để đổi trạng thái'), findsOneWidget);

    // Chạm đổi sang "Có phép" và kiểm tra ghi nhận người sửa.
    await tester.tap(find.text('Có phép').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sửa bởi ${MockSeed.lecturer.name}'), findsOneWidget);

    // 4. Giảng viên bấm gửi Điểm danh bất ngờ (60 giây).
    await tester.scrollUntilVisible(
      find.text('Gửi giữa giờ (60s)'),
      -300,
      scrollable: attendeesScrollable,
    );
    await tester.ensureVisible(find.text('Gửi giữa giờ (60s)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi giữa giờ (60s)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Đang chạy ('), findsOneWidget);

    // Quay lại màn trước, chuyển sang tab Hồ sơ (avatar chữ "VA") để đăng xuất.
    await tester.scrollUntilVisible(
      find.byIcon(Icons.arrow_back_rounded),
      -300,
      scrollable: attendeesScrollable,
    );
    await tester.ensureVisible(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(MockSeed.lecturer.initials));
    await tester.pumpAndSettle();

    final profileScrollable = find
        .descendant(
          of: find.byType(ProfileScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Đăng xuất'),
      300,
      scrollable: profileScrollable,
    );
    await tester.ensureVisible(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();

    // 5. Đăng nhập tài khoản Sinh viên (Nguyễn Quốc Thái) để nhận điểm danh bất ngờ.
    await tester.tap(find.text('Sinh viên'));
    await tester.pump();
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();

    expect(find.text('Chào Thái'), findsOneWidget);
    expect(find.textContaining('Điểm danh bất ngờ'), findsOneWidget);

    // Chạm banner để mở màn xác thực khuôn mặt 60s.
    await tester.tap(find.text('Xác thực'));
    await tester.pumpAndSettle();
    expect(find.text('Điểm danh bất ngờ'), findsOneWidget);

    // Bấm xác thực khuôn mặt -> chọn "Bỏ qua (thử)" do chưa đăng ký khuôn mặt mẫu.
    await tester.tap(find.text('Xác thực khuôn mặt ngay'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa đăng ký khuôn mặt'), findsOneWidget);
    await tester.tap(find.text('Bỏ qua (thử)'));
    await tester.pumpAndSettle();

    expect(find.text('Đã xác thực khuôn mặt'), findsOneWidget);
  });
}
