import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Models/UserModel.dart';
import '../../Services/Auth/AuthService.dart';

class UserGate extends StatelessWidget {
  UserGate({super.key, required this.builder});

  final Widget Function(BuildContext context, UserModel user) builder;

  @override
  Widget build(BuildContext context) {
    UserModel? user = context.watch<AuthService>().user;
    if (user == null) return SizedBox.shrink();
    return KeyedSubtree(key: ValueKey(user.id), child: builder(context, user));
  }
}
