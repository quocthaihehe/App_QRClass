import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'Components/Common/NavScrollListener.dart';
import 'Components/Face/FaceCapture.dart';
import 'Repository/AppRepositories.dart';
import 'Router.dart';
import 'Services/Auth/AuthService.dart';
import 'Services/Face/FaceService.dart';
import 'Services/Leave/LeaveDocumentService.dart';
import 'Services/Leave/LeaveService.dart';
import 'Services/Leave/TeachingLeaveService.dart';
import 'Services/Profile/DeviceChangesService.dart';
import 'Services/Schedule/HistoryService.dart';
import 'Services/Schedule/ScheduleService.dart';
import 'Utils/AppActivity.dart';
import 'Utils/Clock.dart';
import 'Utils/Network/ServerSettings.dart';
import 'Utils/Parameter.dart';
import 'Utils/Theme/ThemeController.dart';

class QRClassApp extends StatefulWidget {
  QRClassApp({
    super.key,
    required this.theme,
    required this.repositories,
    this.serverSettings,
    this.faceCapture = const FaceCapture(),
  });

  final ThemeController theme;
  final AppRepositories repositories;

  final ServerSettings? serverSettings;
  final FaceCapture faceCapture;

  @override
  State<QRClassApp> createState() {
    return _QRClassApp();
  }
}

class _QRClassApp extends State<QRClassApp> {
  late AppRepositories repositories = widget.repositories;
  late AuthService authService = AuthService(repositories.auth);
  late GoRouter router = createRouter(authService);
  late AppLifecycleListener lifecycleListener;
  NavVisibility navVisibility = NavVisibility();
  Clock clock = Clock();

  @override
  void initState() {
    super.initState();
    lifecycleListener = AppLifecycleListener(onStateChange: onLifecycle);
    authService.addListener(onSession);
    onSession();
  }

  /// App xuống nền thì ngắt WebSocket. Hộp thoại xin quyền không tính là rời app
  void onLifecycle(AppLifecycleState state) {
    bool isOpen = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    AppActivity.foreground.value = isOpen;
    repositories.realtime?.setForeground(isOpen);
  }

  void onSession() {
    repositories.realtime?.setSignedIn(authService.isLoggedIn);
  }

  @override
  void dispose() {
    lifecycleListener.dispose();
    authService.removeListener(onSession);
    router.dispose();
    authService.dispose();
    repositories.dispose();
    navVisibility.dispose();
    clock.dispose();
    super.dispose();
  }

  Widget createFrame(BuildContext context, Widget? child) {
    Parameter.width = MediaQuery.sizeOf(context).width;
    Parameter.heigh = MediaQuery.sizeOf(context).height;

    SystemUiOverlayStyle style = SystemUiOverlayStyle.dark;
    if (Theme.of(context).brightness == Brightness.dark) {
      style = SystemUiOverlayStyle.light;
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: style.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.theme),
        ChangeNotifierProvider.value(value: authService),
        ChangeNotifierProvider.value(value: navVisibility),
        ChangeNotifierProvider.value(value: repositories.network),
        Provider.value(value: clock),
        Provider.value(value: widget.serverSettings),
        Provider.value(value: widget.faceCapture),

        Provider.value(value: repositories.auth),
        Provider.value(value: repositories.schedule),
        Provider.value(value: repositories.attendance),
        Provider.value(value: repositories.surprise),
        Provider.value(value: repositories.leave),
        Provider.value(value: repositories.face),

        // Service của các màn dùng setState
        Provider.value(value: ScheduleService(repositories.schedule, repositories.attendance)),
        Provider.value(value: HistoryService(repositories.attendance)),
        Provider.value(value: LeaveService(repositories.leave)),
        Provider.value(value: TeachingLeaveService(repositories.teachingLeave)),
        Provider.value(value: LeaveDocumentService()),
        Provider.value(value: FaceService(repositories.face)),
        Provider.value(value: DeviceChangesService(repositories.auth, repositories.face)),
      ],
      child: Consumer<ThemeController>(
        builder: (context, theme, child) => MaterialApp.router(
          title: 'QRClass',
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          theme: theme.light,
          darkTheme: theme.dark,
          themeMode: theme.mode,
          // Bảng chọn ngày, chọn giờ hiện tiếng Việt
          locale: Locale('vi'),
          supportedLocales: [Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          themeAnimationStyle: AnimationStyle.noAnimation,
          builder: createFrame,
        ),
      ),
    );
  }
}
