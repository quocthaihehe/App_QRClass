import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/app_user.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';

/// Chỉ dựng màn hình khi đã có người dùng đăng nhập. Gắn key theo người dùng
/// để ViewModel được tạo lại khi đổi tài khoản.
class UserGate extends StatelessWidget {
  const UserGate({super.key, required this.builder});

  final Widget Function(BuildContext context, AppUser user) builder;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    if (user == null) return const SizedBox.shrink();
    return KeyedSubtree(key: ValueKey(user.id), child: builder(context, user));
  }
}
