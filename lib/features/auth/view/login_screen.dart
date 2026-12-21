import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/qr_logo.dart';
import '../../../data/mock/mock_seed.dart';
import '../viewmodel/auth_viewmodel.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fill(String email) {
    HapticFeedback.selectionClick();
    setState(() {
      _email.text = email;
      _password.text = MockSeed.password;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    await context.read<AuthViewModel>().login(_email.text, _password.text);
  }

  Future<void> _requestDeviceChange() async {
    FocusScope.of(context).unfocus();
    await context.read<AuthViewModel>().requestDeviceChange(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<AuthViewModel>();
    final useMock = context.read<AppConfig>().useMock;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            const OfflineBanner(margin: EdgeInsets.only(bottom: 16)),
            const QrLogo(size: 30),
            const SizedBox(height: 44),
            Text(
              'Vào lớp,\nquét là xong.',
              style: AppText.display(38, c.text, spacing: -0.03, height: 1.05),
            ),
            const SizedBox(height: 12),
            Text(
              'Đăng nhập bằng tài khoản sinh viên hoặc giảng viên.',
              style: AppText.body(15, c.muted, height: 1.4),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              style: AppText.body(16, c.text),
              decoration: const InputDecoration(hintText: 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _hide,
              onSubmitted: (_) => _submit(),
              style: AppText.body(16, c.text),
              decoration: InputDecoration(
                hintText: 'Mật khẩu',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hide = !_hide),
                  icon: Icon(
                    _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: c.muted,
                    size: 20,
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: vm.error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 12, left: 4),
                      child: Text(vm.error!, style: AppText.body(14, c.danger)),
                    ),
            ),
            const SizedBox(height: 20),
            AppButton(label: 'Đăng nhập', loading: vm.loading, onTap: _submit),
            if (vm.deviceBlocked) ...[
              const SizedBox(height: 12),
              AppButton(
                label: vm.deviceChangePending ? 'Đã gửi, chờ giảng viên duyệt' : 'Gửi yêu cầu đổi máy',
                icon: Icons.phonelink_setup_rounded,
                kind: AppButtonKind.secondary,
                loading: vm.loading,
                onTap: vm.deviceChangePending ? null : _requestDeviceChange,
              ),
            ],
            const SizedBox(height: 28),
            Text('Tài khoản mẫu', style: AppText.body(13, c.muted, weight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                _QuickChip(label: 'Sinh viên', onTap: () => _fill(MockSeed.student.email)),
                const SizedBox(width: 10),
                _QuickChip(label: 'Giảng viên', onTap: () => _fill(MockSeed.lecturer.email)),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              useMock
                  ? 'Bản này chạy dữ liệu mẫu lưu ngay trên máy. Mật khẩu chung của hai tài khoản là ${MockSeed.password}.'
                  : 'Đang kết nối máy chủ ${context.read<AppConfig>().apiBaseUrl}. Mỗi tài khoản sinh viên chỉ dùng được trên một điện thoại.',
              style: AppText.body(13, c.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: c.soft,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(label, style: AppText.body(14, c.accent, weight: FontWeight.w600)),
      ),
    );
  }
}
