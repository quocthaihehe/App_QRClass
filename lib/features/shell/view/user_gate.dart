import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/app_user.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';

/// Chỉ dựng màn hình khi đã có người đăng nhập, và đưa người dùng đó cho màn hình.
class UserGate extends StatelessWidget {
  const UserGate({super.key, required this.builder});

  final Widget Function(AppUser user) builder;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    if (user == null) return const SizedBox.shrink(); // chưa đăng nhập: để trống
    // Gắn key theo người dùng: đổi tài khoản thì màn hình được tạo lại từ đầu
    return KeyedSubtree(key: ValueKey(user.id), child: builder(user));
  }
}
