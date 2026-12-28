import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_logo.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../data/mock/mock_seed.dart';
import '../viewmodel/auth_viewmodel.dart';

/// Màn hình đăng nhập.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController(); // giữ chữ trong ô Email
  final _password = TextEditingController(); // giữ chữ trong ô Mật khẩu
  bool _hidePassword = true; // hiện dấu chấm thay cho mật khẩu

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Điền sẵn một tài khoản mẫu.
  void _fill(String email) {
    _email.text = email;
    _password.text = MockSeed.password;
  }

  /// Bấm nút Đăng nhập. Thành công thì router tự chuyển sang Trang chủ.
  void _submit() {
    FocusScope.of(context).unfocus(); // ẩn bàn phím
    context.read<AuthViewModel>().login(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<AuthViewModel>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            // Logo và lời chào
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

            // Ô nhập email
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress, // bàn phím có sẵn dấu @
              textInputAction: TextInputAction.next, // phím Enter chuyển sang ô sau
              autocorrect: false,
              style: AppText.body(16, c.text),
              decoration: const InputDecoration(hintText: 'Email'),
            ),
            const SizedBox(height: 12),

            // Ô nhập mật khẩu, có nút con mắt để xem hoặc ẩn
            TextField(
              controller: _password,
              obscureText: _hidePassword,
              onSubmitted: (_) => _submit(), // phím Enter là đăng nhập luôn
              style: AppText.body(16, c.text),
              decoration: InputDecoration(
                hintText: 'Mật khẩu',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(
                    _hidePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: c.muted,
                    size: 20,
                  ),
                ),
              ),
            ),

            // Thông báo lỗi, chỉ hiện khi có lỗi
            if (vm.error != null) ...[
              const SizedBox(height: 12),
              Text(vm.error!, style: AppText.body(14, c.danger)),
            ],
            const SizedBox(height: 20),
            AppButton(label: 'Đăng nhập', loading: vm.loading, onTap: _submit),
            const SizedBox(height: 28),

            // Các tài khoản mẫu, bấm vào để điền sẵn
            Text('Tài khoản mẫu', style: AppText.body(13, c.muted, weight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10, // cách nhau theo chiều ngang
              runSpacing: 10, // cách nhau giữa các dòng
              children: [
                PillButton(
                  label: 'Sinh viên ${MockSeed.student.firstName}',
                  onTap: () => _fill(MockSeed.student.email),
                ),
                for (final lecturer in MockSeed.lecturers)
                  PillButton(
                    label: 'GV ${lecturer.name}',
                    onTap: () => _fill(lecturer.email),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'Mật khẩu chung của các tài khoản mẫu là ${MockSeed.password}. '
              'Cần chạy máy chủ trước khi đăng nhập.',
              style: AppText.body(13, c.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
