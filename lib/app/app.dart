import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/config/app_config.dart';
import '../core/location/location_service.dart';
import '../core/network/network_status.dart';
import '../core/theme/theme_controller.dart';
import '../core/utils/clock.dart';
import '../core/widgets/nav_scroll_listener.dart';
import '../data/app_repositories.dart';
import '../data/mock/mock_database.dart';
import '../data/repositories/repositories.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import 'router.dart';

class QRClassApp extends StatefulWidget {
  const QRClassApp({
    super.key,
    required this.db,
    required this.theme,
    this.repositories,
  });

  final MockDatabase db;
  final ThemeController theme;

  /// Bỏ trống thì dùng toàn bộ Mock trên [db] (test và chạy không có server).
  final AppRepositories? repositories;

  @override
  State<QRClassApp> createState() => _QRClassAppState();
}

class _QRClassAppState extends State<QRClassApp> {
  late final AppRepositories _repos =
      widget.repositories ?? AppRepositories.mock(widget.db, location: FixedLocationService());
  late final AuthViewModel _auth = AuthViewModel(_repos.auth);
  late final NavVisibility _nav = NavVisibility();
  late final Clock _clock = Clock();
  late final GoRouter _router = buildRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    _repos.realtime?.dispose();
    _repos.network.dispose();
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
        Provider<LocationService>.value(value: _repos.location),
        Provider<AuthRepository>.value(value: _repos.auth),
        Provider<ScheduleRepository>.value(value: _repos.schedule),
        Provider<AttendanceRepository>.value(value: _repos.attendance),
        Provider<SurpriseCheckRepository>.value(value: _repos.surpriseChecks),
        Provider<LeaveRepository>.value(value: _repos.leave),
        Provider<FaceRepository>.value(value: _repos.face),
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
