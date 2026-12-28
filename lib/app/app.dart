import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_controller.dart';
import '../core/utils/clock.dart';
import '../core/widgets/nav_scroll_listener.dart';
import '../data/data_notifier.dart';
import '../data/repositories/attendance_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/face_repository.dart';
import '../data/repositories/leave_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import 'router.dart';

/// Widget gốc: tạo các đối tượng dùng chung và phát cho mọi màn hình.
class QRClassApp extends StatefulWidget {
  const QRClassApp({super.key, required this.theme});

  final ThemeController theme;

  @override
  State<QRClassApp> createState() => _QRClassAppState();
}

class _QRClassAppState extends State<QRClassApp> {
  final _notifier = DataNotifier(); // báo khi dữ liệu thay đổi
  final _nav = NavVisibility(); // ẩn hiện thanh điều hướng
  final _clock = Clock(); // đồng hồ chạy mỗi giây
  final _auth = AuthViewModel(AuthRepository()); // người dùng đang đăng nhập
  late final GoRouter _router = buildRouter(_auth); // danh sách màn hình

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    _nav.dispose();
    _clock.dispose();
    _notifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // MultiProvider đặt các đối tượng ở gốc. Màn hình lấy ra bằng:
    //   context.read<Lớp>()  - lấy một lần
    //   context.watch<Lớp>() - lấy và tự vẽ lại mỗi khi đối tượng thay đổi
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.theme),
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _nav),
        ChangeNotifierProvider.value(value: _notifier),
        Provider.value(value: _clock),
        Provider(create: (_) => ScheduleRepository()),
        Provider(create: (_) => AttendanceRepository(_notifier)),
        Provider(create: (_) => LeaveRepository(_notifier)),
        Provider(create: (_) => FaceRepository(_notifier)),
      ],
      child: Builder(builder: _buildMaterialApp),
    );
  }

  Widget _buildMaterialApp(BuildContext context) {
    final theme = context.watch<ThemeController>(); // đổi màu thì vẽ lại cả app
    return MaterialApp.router(
      title: 'QRClass',
      debugShowCheckedModeBanner: false, // bỏ chữ DEBUG ở góc
      routerConfig: _router,
      theme: theme.light, // giao diện sáng
      darkTheme: theme.dark, // giao diện tối
      themeMode: theme.mode, // sáng, tối hay theo máy
      builder: (context, child) {
        // Chọn màu biểu tượng pin, sóng... cho dễ nhìn trên nền sáng hoặc tối
        final dark = Theme.of(context).brightness == Brightness.dark;
        final style = dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: style.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
          child: child!,
        );
      },
    );
  }
}
