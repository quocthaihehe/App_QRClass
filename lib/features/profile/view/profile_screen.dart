import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palettes.dart';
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
    final useMock = config.useMock;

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
            Row(
              children: [
                for (final p in AppPalettes.all) ...[
                  Expanded(
                    child: _PaletteCard(
                      spec: p,
                      selected: theme.paletteId == p.id,
                      onTap: () => theme.setPalette(p.id),
                    ),
                  ),
                  if (p != AppPalettes.all.last) const SizedBox(width: 10),
                ],
              ],
            ),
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
                      trailing: StatusChip(
                        label: vm.faceRegistered ? 'Đã đăng ký' : 'Chưa đăng ký',
                        tone: vm.faceRegistered ? ChipTone.success : ChipTone.warning,
                      ),
                      onTap: () => context.push('/face'),
                    ),
                    _Divider(),
                  ] else ...[
                    _Row(
                      icon: Icons.phonelink_setup_rounded,
                      title: 'Yêu cầu đổi điện thoại',
                      onTap: () => context.push('/device-changes'),
                    ),
                    _Divider(),
                  ],
                  if (useMock) ...[
                    _Row(
                      icon: Icons.restart_alt_rounded,
                      title: 'Đặt lại dữ liệu mẫu',
                      onTap: () => _confirmReset(context),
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
                useMock ? 'QRClass 1.0 · dữ liệu mẫu trên máy' : 'QRClass 1.0 · máy chủ ${config.apiBaseUrl}',
                style: AppText.body(12, c.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final c = context.colors;
    final auth = context.read<AuthViewModel>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Đặt lại dữ liệu mẫu?', style: AppText.display(20, c.text)),
        content: Text(
          'Điểm danh, đơn nghỉ và đăng ký khuôn mặt sẽ về như lúc mới cài. Bạn sẽ được đăng xuất.',
          style: AppText.body(14, c.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Huỷ', style: AppText.body(14, c.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Đặt lại', style: AppText.body(14, c.danger, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok == true) await auth.resetDemoData();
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

class _PaletteCard extends StatelessWidget {
  const _PaletteCard({required this.spec, required this.selected, required this.onTap});

  final PaletteSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = spec.of(dark ? Brightness.dark : Brightness.light);
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 54,
              decoration: BoxDecoration(color: p.bg, borderRadius: BorderRadius.circular(14)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _dot(p.accent),
                  const SizedBox(width: 5),
                  _dot(p.text),
                  const SizedBox(width: 5),
                  _dot(p.card),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              spec.name,
              maxLines: 2,
              style: AppText.body(12, c.text, weight: FontWeight.w600, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        ),
      );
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
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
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
