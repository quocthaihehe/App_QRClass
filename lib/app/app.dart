import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_controller.dart';
import '../core/utils/clock.dart';
import '../core/widgets/nav_scroll_listener.dart';
import '../data/api/api_client.dart';
import '../data/api/api_repositories.dart';
import '../data/repositories/repositories.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import 'router.dart';

class QRClassApp extends StatefulWidget {
  const QRClassApp({super.key, required this.api, required this.theme});

  final ApiClient api;
  final ThemeController theme;

  @override
  State<QRClassApp> createState() => _QRClassAppState();
}

class _QRClassAppState extends State<QRClassApp> {
  late final AuthRepository _authRepo = ApiAuthRepository(widget.api);
  late final ScheduleRepository _scheduleRepo = ApiScheduleRepository(widget.api);
  late final AttendanceRepository _attendanceRepo = ApiAttendanceRepository(widget.api);
  late final LeaveRepository _leaveRepo = ApiLeaveRepository(widget.api);
  late final FaceRepository _faceRepo = ApiFaceRepository(widget.api);
  late final AuthViewModel _auth = AuthViewModel(_authRepo);
  late final NavVisibility _nav = NavVisibility();
  late final Clock _clock = Clock();
  late final GoRouter _router = buildRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    _nav.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: widget.theme),
        ChangeNotifierProvider<ApiClient>.value(value: widget.api),
        ChangeNotifierProvider<AuthViewModel>.value(value: _auth),
        ChangeNotifierProvider<NavVisibility>.value(value: _nav),
        Provider<Clock>.value(value: _clock),
        Provider<AuthRepository>.value(value: _authRepo),
        Provider<ScheduleRepository>.value(value: _scheduleRepo),
        Provider<AttendanceRepository>.value(value: _attendanceRepo),
        Provider<LeaveRepository>.value(value: _leaveRepo),
        Provider<FaceRepository>.value(value: _faceRepo),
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
            themeAnimationDuration: const Duration(milliseconds: 300),
            themeAnimationCurve: Curves.easeOut,
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              final base = dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: base.copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.transparent,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
          );
        },
      ),
    );
  }
}
