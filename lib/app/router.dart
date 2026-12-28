import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models/app_user.dart';
import '../features/auth/view/login_screen.dart';
import '../features/auth/viewmodel/auth_viewmodel.dart';
import '../features/face/view/face_requests_screen.dart';
import '../features/face/view/face_screen.dart';
import '../features/history/view/history_screen.dart';
import '../features/home/view/home_screen.dart';
import '../features/leave/view/leave_screen.dart';
import '../features/profile/view/profile_screen.dart';
import '../features/scan/view/scan_screen.dart';
import '../features/schedule/view/schedule_screen.dart';
import '../features/session_qr/view/attendees_screen.dart';
import '../features/session_qr/view/session_qr_screen.dart';
import '../features/shell/view/shell_screen.dart';
import '../features/shell/view/user_gate.dart';

/// Khai báo các màn hình của app và đường dẫn tới từng màn.
GoRouter buildRouter(AuthViewModel auth) {
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: auth, // đăng nhập, đăng xuất thì chạy lại redirect

    // Chặn người chưa đăng nhập. Trả về null nghĩa là cho đi tiếp.
    redirect: (context, state) {
      final atLogin = state.matchedLocation == '/login';
      if (!auth.isLoggedIn) return atLogin ? null : '/login';
      if (atLogin) return '/home';
      return null;
    },

    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),

      // 5 màn hình chính nằm trong khung có thanh điều hướng ở dưới
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => ShellScreen(navigationShell: shell),
        branches: [
          _tab('/home', (user) => HomeScreen(user: user)),
          _tab('/schedule', (user) => ScheduleScreen(user: user)),
          // Nút QR: sinh viên thì quét mã, giảng viên thì hiện mã
          _tab('/qr', (user) {
            if (user.isStudent) return ScanScreen(user: user);
            return SessionQrScreen(user: user);
          }),
          _tab('/leave', (user) => LeaveScreen(user: user)),
          _tab('/profile', (user) => ProfileScreen(user: user)),
        ],
      ),

      // Các màn hình phụ, mở đè lên trên
      _page('/history', (user) => HistoryScreen(user: user)),
      _page('/face', (_) => const FaceScreen()),
      _page('/face-requests', (_) => const FaceRequestsScreen()),
      GoRoute(
        path: '/session/:id/attendees', // :id là mã buổi học
        builder: (_, state) => AttendeesScreen(sessionId: state.pathParameters['id']!),
      ),
    ],
  );
}

/// Tạo một màn hình cần đăng nhập.
GoRoute _page(String path, Widget Function(AppUser user) screen) {
  return GoRoute(path: path, builder: (_, _) => UserGate(builder: screen));
}

/// Tạo một thẻ của thanh điều hướng.
StatefulShellBranch _tab(String path, Widget Function(AppUser user) screen) {
  return StatefulShellBranch(routes: [_page(path, screen)]);
}
