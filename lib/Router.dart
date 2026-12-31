import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'Components/Common/UserGate.dart';
import 'Models/UserModel.dart';
import 'Services/Auth/AuthService.dart';
import 'Views/Attendance/AttendeesView.dart';
import 'Views/Attendance/PairDisplayView.dart';
import 'Views/Attendance/ScanView.dart';
import 'Views/Attendance/SessionQrView.dart';
import 'Views/Attendance/SurpriseVerifyView.dart';
import 'Views/Auth/LoginView.dart';
import 'Views/Face/FaceView.dart';
import 'Views/Home/HomeView.dart';
import 'Views/Home/ShellView.dart';
import 'Views/Leave/LeaveDocumentView.dart';
import 'Views/Leave/LeaveView.dart';
import 'Views/Leave/TeachingLeaveView.dart';
import 'Views/Profile/DeviceChangesView.dart';
import 'Views/Profile/ProfileView.dart';
import 'Views/Schedule/HistoryView.dart';
import 'Views/Schedule/ScheduleView.dart';

GoRouter createRouter(AuthService authService) {
  GlobalKey<NavigatorState> rootKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/home',
    refreshListenable: authService,
    redirect: (context, state) => checkLogin(authService, state.matchedLocation),
    routes: [
      GoRoute(path: '/login', builder: (context, state) => LoginView()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => UserGate(
          builder: (context, user) => ShellView(user: user, navigationShell: shell),
        ),
        branches: [
          tab('/home', (user) => HomeView(user: user)),
          tab('/schedule', (user) => ScheduleView(user: user)),
          tab('/qr', (user) => user.isStudent ? ScanView() : SessionQrView()),
          tab('/leave', (user) => LeaveView(user: user)),
          tab('/profile', (user) => ProfileView(user: user)),
        ],
      ),

      // Các màn phụ, mở đè lên thanh menu
      GoRoute(
        path: '/history',
        parentNavigatorKey: rootKey,
        builder: (context, state) => HistoryView(),
      ),
      GoRoute(
        path: '/face',
        parentNavigatorKey: rootKey,
        builder: (context, state) => FaceView(),
      ),
      GoRoute(
        path: '/device-changes',
        parentNavigatorKey: rootKey,
        builder: (context, state) => DeviceChangesView(),
      ),
      GoRoute(
        path: '/leave-document/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) => LeaveDocumentView(leaveId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/teaching-leaves',
        parentNavigatorKey: rootKey,
        builder: (context, state) => TeachingLeaveView(),
      ),
      GoRoute(
        path: '/teaching-leaves/:id/document',
        parentNavigatorKey: rootKey,
        builder: (context, state) => LeaveDocumentView(
          leaveId: state.pathParameters['id']!,
          isTeaching: true,
        ),
      ),
      GoRoute(
        path: '/session/:id/attendees',
        parentNavigatorKey: rootKey,
        builder: (context, state) => AttendeesView(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/session/:id/pair',
        parentNavigatorKey: rootKey,
        builder: (context, state) => PairDisplayView(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/surprise/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(
          builder: (context, user) => SurpriseVerifyView(
            checkId: state.pathParameters['id']!,
            user: user,
          ),
        ),
      ),
    ],
  );
}

StatefulShellBranch tab(String path, Widget Function(UserModel user) createView) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => UserGate(builder: (context, user) => createView(user)),
      ),
    ],
  );
}

/// Chưa đăng nhập thì về màn đăng nhập. Trả null là cho đi tiếp
String? checkLogin(AuthService authService, String location) {
  if (!authService.isLoggedIn && location != '/login') return '/login';
  if (authService.isLoggedIn && location == '/login') return '/home';
  return null;
}
