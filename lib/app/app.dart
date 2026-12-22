import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/config/app_config.dart';
import '../core/config/server_settings.dart';
import '../core/network/network_status.dart';
import '../core/theme/theme_controller.dart';
import '../core/utils/app_activity.dart';
import '../core/utils/clock.dart';
import '../core/widgets/nav_scroll_listener.dart';
import '../data/app_repositories.dart';
import '../data/repositories/repositories.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import '../features/face/face_capture.dart';
import 'router.dart';

class QRClassApp extends StatefulWidget {
  const QRClassApp({
    super.key,
    required this.theme,
    required this.repositories,
    this.server,
  });

  final ThemeController theme;

  final AppRepositories repositories;

  /// Bỏ trống thì màn đăng nhập không cho đổi địa chỉ máy chủ.
  final ServerSettings? server;

  @override
  State<QRClassApp> createState() => _QRClassAppState();
}

class _QRClassAppState extends State<QRClassApp> {
  late final AppRepositories _repos = widget.repositories;
  late final AuthViewModel _auth = AuthViewModel(_repos.auth);
  late final NavVisibility _nav = NavVisibility();
  late final Clock _clock = Clock();
  late final GoRouter _router = buildRouter(_auth);

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    _auth.addListener(_onSession);
    _onSession();
  }

  /// Hộp thoại xin quyền làm app tạm "inactive", lúc đó vẫn tính là đang mở.
  void _onLifecycle(AppLifecycleState state) {
    final open = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    AppActivity.foreground.value = open;
    _repos.realtime?.setForeground(open);
  }

  void _onSession() => _repos.realtime?.setSignedIn(_auth.isLoggedIn);

  @override
  void dispose() {
    _lifecycle.dispose();
    _auth.removeListener(_onSession);
    _router.dispose();
    _auth.dispose();
    _repos.dispose();
    _nav.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: widget.theme),
        ChangeNotifierProvider<AuthViewModel>.value(value: _auth),
        ChangeNotifierProvider<NavVisibility>.value(value: _nav),
        Provider<Clock>.value(value: _clock),
        Provider<AppConfig>.value(value: _repos.config),
        ChangeNotifierProvider<NetworkStatus>.value(value: _repos.network),
        Provider<AuthRepository>.value(value: _repos.auth),
        Provider<ScheduleRepository>.value(value: _repos.schedule),
        Provider<AttendanceRepository>.value(value: _repos.attendance),
        Provider<SurpriseCheckRepository>.value(value: _repos.surpriseChecks),
        Provider<LeaveRepository>.value(value: _repos.leave),
        Provider<FaceRepository>.value(value: _repos.face),
        Provider<FaceCapture>.value(value: _repos.faceCapture),
        Provider<ServerSettings?>.value(value: widget.server),
      ],
      child: Consumer<ThemeController>(
        builder: (context, tc, _) {
          return MaterialApp.router(
            title: 'QRClass',
            debugShowCheckedModeBanner: false,
            routerConfig: _router,
            theme: tc.light,
            darkTheme: tc.dark,
            themeMode: tc.mode,
            // Đổi sáng/tối ngay, không dựng lại cả app ở từng khung hình trung gian.
            themeAnimationStyle: AnimationStyle.noAnimation,
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              final base = dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: base.copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.transparent,
                ),
                // Cỡ chữ hệ thống phóng quá to sẽ làm vỡ các ô cố định, nên giới hạn ở 1,3 lần.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
