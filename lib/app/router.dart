import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models/app_user.dart';
import '../features/auth/view/login_screen.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import '../features/face/view/face_screen.dart';
import '../features/history/view/history_screen.dart';
import '../features/home/view/home_screen.dart';
import '../features/leave/view/leave_screen.dart';
import '../features/profile/view/device_changes_screen.dart';
import '../features/profile/view/profile_screen.dart';
import '../features/scan/view/scan_screen.dart';
import '../features/schedule/view/schedule_screen.dart';
import '../features/session_qr/view/attendance_map_screen.dart';
import '../features/session_qr/view/attendees_screen.dart';
import '../features/session_qr/view/pair_display_screen.dart';
import '../features/session_qr/view/session_qr_screen.dart';
import '../features/shell/view/shell_screen.dart';
import '../features/shell/view/user_gate.dart';
import '../features/surprise/view/surprise_verify_screen.dart';

GoRouter buildRouter(AuthViewModel auth) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/home',
    refreshListenable: auth,
    redirect: (context, state) {
      final atLogin = state.matchedLocation == '/login';
      if (!auth.isLoggedIn) return atLogin ? null : '/login';
      if (atLogin) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScreen(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => UserGate(builder: (_, u) => HomeScreen(user: u)),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/schedule',
              builder: (context, state) => UserGate(builder: (_, u) => ScheduleScreen(user: u)),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/qr',
              builder: (context, state) => UserGate(
                builder: (_, u) => u.role == UserRole.student
                    ? ScanScreen(user: u)
                    : SessionQrScreen(user: u),
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/leave',
              builder: (context, state) => UserGate(builder: (_, u) => LeaveScreen(user: u)),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => UserGate(builder: (_, u) => ProfileScreen(user: u)),
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '/history',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(builder: (_, u) => HistoryScreen(user: u)),
      ),
      GoRoute(
        path: '/face',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(builder: (_, u) => FaceScreen(user: u)),
      ),
      GoRoute(
        path: '/session/:id/attendees',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(
          builder: (_, u) => AttendeesScreen(
            sessionId: state.pathParameters['id']!,
            lecturer: u,
          ),
        ),
      ),
      GoRoute(
        path: '/session/:id/map',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(
          builder: (_, u) => AttendanceMapScreen(
            sessionId: state.pathParameters['id']!,
            lecturer: u,
          ),
        ),
      ),
      GoRoute(
        path: '/session/:id/pair',
        parentNavigatorKey: rootKey,
        builder: (context, state) => PairDisplayScreen(sessionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/device-changes',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const DeviceChangesScreen(),
      ),
      GoRoute(
        path: '/surprise/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) => UserGate(
          builder: (_, u) => SurpriseVerifyScreen(
            checkId: state.pathParameters['id']!,
            user: u,
          ),
        ),
      ),
    ],
  );
}
