import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/server_settings.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/qr_logo.dart';
import '../viewmodel/auth_viewmodel.dart';

/// Tài khoản điền nhanh lúc thử, có sau khi nhập lớp bằng nhap-lop.bat. Bản phát hành không hiện.
const _quickStudent = 'sinhvien1@qrclass.app';
const _quickLecturer = 'nguyenchitoan@qrclass.app';
const _quickPassword = '123456';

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
      _password.text = _quickPassword;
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

  Future<void> _changeServer(ServerSettings server, String current) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.colors.card,
        builder: (_) => _ServerSheet(server: server, current: current),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final server = context.read<ServerSettings?>();
    final vm = context.watch<AuthViewModel>();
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
              autofillHints: const [AutofillHints.username],
              style: AppText.body(16, c.text),
              decoration: const InputDecoration(hintText: 'Email hoặc mã số'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _hide,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _submit(),
              style: AppText.body(16, c.text),
              decoration: InputDecoration(
                hintText: 'Mật khẩu',
                suffixIcon: IconButton(
                  tooltip: _hide ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  onPressed: () => setState(() => _hide = !_hide),
                  icon: Icon(
                    _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: c.muted,
                    size: 20,
                  ),
                ),
              ),
            ),
            if (vm.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12, left: 4),
                child: Text(vm.error!, style: AppText.body(14, c.danger)),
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
            if (!kReleaseMode) ...[
              const SizedBox(height: 28),
              Text('Đăng nhập nhanh', style: AppText.body(13, c.muted, weight: FontWeight.w600)),
              const SizedBox(height: 10),
              Row(
                children: [
                  _QuickChip(label: 'Sinh viên', onTap: () => _fill(_quickStudent)),
                  const SizedBox(width: 10),
                  _QuickChip(label: 'Giảng viên', onTap: () => _fill(_quickLecturer)),
                ],
              ),
            ],
            const SizedBox(height: 28),
            Text(
              'Đang kết nối máy chủ ${context.read<AppConfig>().apiBaseUrl}. Mỗi tài khoản sinh viên chỉ dùng được trên một điện thoại.',
              style: AppText.body(13, c.muted, height: 1.45),
            ),
            if (server != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _changeServer(server, context.read<AppConfig>().apiBaseUrl),
                  icon: Icon(Icons.dns_outlined, size: 18, color: c.accent),
                  label: Text(
                    'Đổi địa chỉ máy chủ',
                    style: AppText.body(14, c.accent, weight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Nhập địa chỉ máy chủ, kiểm tra kết nối được rồi mới lưu.
class _ServerSheet extends StatefulWidget {
  const _ServerSheet({required this.server, required this.current});

  final ServerSettings server;
  final String current;

  @override
  State<_ServerSheet> createState() => _ServerSheetState();
}

class _ServerSheetState extends State<_ServerSheet> {
  late final _address = TextEditingController(text: widget.current.replaceFirst('http://', ''));
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    final error = await widget.server.connect(_address.text);
    // Kết nối được thì app đã dựng lại từ đầu, bảng này không còn nữa.
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Địa chỉ máy chủ', style: AppText.display(22, c.text)),
          const SizedBox(height: 6),
          Text(
            'Nhập địa chỉ hiện ở cửa sổ server trên laptop. Điện thoại và laptop phải chung một WiFi.',
            style: AppText.body(14, c.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _address,
            keyboardType: TextInputType.url,
            autocorrect: false,
            onSubmitted: (_) => _save(),
            style: AppText.body(16, c.text),
            decoration: const InputDecoration(hintText: '192.168.1.10:3000'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: AppText.body(14, c.danger, height: 1.4)),
            ),
          const SizedBox(height: 18),
          AppButton(label: 'Kiểm tra và lưu', loading: _checking, onTap: _save),
        ],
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
