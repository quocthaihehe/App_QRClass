import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../viewmodel/profile_viewmodel.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ProfileViewModel(user: user, face: ctx.read<FaceRepository>()),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final theme = context.watch<ThemeController>();
    final c = context.colors;
    final user = vm.user;
    final isStudent = user.role == UserRole.student;
    final config = context.read<AppConfig>();

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            Text('Hồ sơ', style: AppText.display(32, c.text, spacing: -0.02)),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.all(18),
              radius: 28,
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                    child: Text(user.initials, style: AppText.display(22, c.onAccent)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.display(20, c.text),
                        ),
                        const SizedBox(height: 3),
                        Text(user.code, style: AppText.mono(13, c.muted)),
                        const SizedBox(height: 8),
                        StatusChip(
                          label: isStudent ? 'Sinh viên' : 'Giảng viên',
                          tone: ChipTone.accent,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(user.department, style: AppText.body(13, c.muted)),
            ),
            const SizedBox(height: 26),
            const SectionHeader(title: 'Giao diện'),
            const SizedBox(height: 12),
            _ModeSwitch(mode: theme.mode, onChanged: theme.setMode),
            const SizedBox(height: 26),
            const SectionHeader(title: 'Tài khoản'),
            const SizedBox(height: 12),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  if (isStudent) ...[
                    _Row(
                      icon: Icons.history_rounded,
                      title: 'Lịch sử điểm danh',
                      onTap: () => context.push('/history'),
                    ),
                    _Divider(),
                    _Row(
                      icon: Icons.face_retouching_natural_rounded,
                      title: 'Khuôn mặt',
                      trailing: switch (vm.faceStatus) {
                        null => null,
                        FaceStatus(changePending: true) =>
                          const StatusChip(label: 'Chờ duyệt', tone: ChipTone.warning),
                        FaceStatus(registered: true) =>
                          const StatusChip(label: 'Đã đăng ký', tone: ChipTone.success),
                        _ => const StatusChip(label: 'Chưa đăng ký', tone: ChipTone.warning),
                      },
                      onTap: () => context.push('/face'),
                    ),
                    _Divider(),
                  ] else ...[
                    _Row(
                      icon: Icons.phonelink_setup_rounded,
                      title: 'Yêu cầu cần duyệt',
                      onTap: () => context.push('/device-changes'),
                    ),
                    _Divider(),
                  ],
                  _Row(
                    icon: Icons.logout_rounded,
                    title: 'Đăng xuất',
                    danger: true,
                    onTap: () => context.read<AuthViewModel>().logout(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: Text(
                'QRClass 1.0 · máy chủ ${config.apiBaseUrl}',
                style: AppText.body(12, c.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, indent: 56, color: context.colors.line);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = danger ? c.danger : c.text;
    return Pressable(
      onTap: onTap,
      scale: 0.99,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 22, color: danger ? c.danger : c.muted),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: AppText.body(15, color, weight: FontWeight.w600))),
            if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
            if (!danger) Icon(Icons.chevron_right_rounded, color: c.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget seg(String label, ThemeMode m) {
      final on = mode == m;
      return Expanded(
        child: Pressable(
          onTap: () => onChanged(m),
          scale: 0.97,
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? c.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              label,
              style: AppText.body(13, on ? c.onAccent : c.muted, weight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          seg('Theo máy', ThemeMode.system),
          seg('Sáng', ThemeMode.light),
          seg('Tối', ThemeMode.dark),
        ],
      ),
    );
  }
}
