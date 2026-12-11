import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/theme_controller.dart';
import '../core/utils/clock.dart';
import '../core/widgets/nav_scroll_listener.dart';
import '../data/mock/mock_database.dart';
import '../data/mock/mock_repositories.dart';
import '../data/repositories/repositories.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import 'router.dart';

class QRClassApp extends StatefulWidget {
  const QRClassApp({super.key, required this.db, required this.theme});

  final MockDatabase db;
  final ThemeController theme;

  @override
  State<QRClassApp> createState() => _QRClassAppState();
}

class _QRClassAppState extends State<QRClassApp> {
  late final AuthRepository _authRepo = MockAuthRepository(widget.db);
  late final ScheduleRepository _scheduleRepo = MockScheduleRepository(widget.db);
  late final AttendanceRepository _attendanceRepo = MockAttendanceRepository(widget.db);
  late final SurpriseCheckRepository _surpriseRepo = MockSurpriseCheckRepository(widget.db);
  late final LeaveRepository _leaveRepo = MockLeaveRepository(widget.db);
  late final FaceRepository _faceRepo = MockFaceRepository(widget.db);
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
        ChangeNotifierProvider<AuthViewModel>.value(value: _auth),
        ChangeNotifierProvider<NavVisibility>.value(value: _nav),
        Provider<Clock>.value(value: _clock),
        Provider<AuthRepository>.value(value: _authRepo),
        Provider<ScheduleRepository>.value(value: _scheduleRepo),
        Provider<AttendanceRepository>.value(value: _attendanceRepo),
        Provider<SurpriseCheckRepository>.value(value: _surpriseRepo),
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
