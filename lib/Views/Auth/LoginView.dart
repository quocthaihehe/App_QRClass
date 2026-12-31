import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../Components/Auth/ServerSheet.dart';
import '../../Components/Common/AppButton.dart';
import '../../Components/Common/OfflineBanner.dart';
import '../../Components/Common/Pressable.dart';
import '../../Components/Common/QrLogo.dart';
import '../../Services/Auth/AuthService.dart';
import '../../Utils/Network/ServerSettings.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

/// Tài khoản điền nhanh khi thử, bản phát hành không hiện
/// Phải trùng với tài khoản mẫu trong server/src/db/seed.ts
const String quickStudent = 'sv@qrclass.app';
const String quickLecturer = 'gv@qrclass.app';
const String quickPassword = '123456';

class LoginView extends StatefulWidget {
  LoginView({super.key});

  @override
  State<LoginView> createState() {
    return _LoginView();
  }
}

class _LoginView extends State<LoginView> {
  late AuthService authService = context.read<AuthService>();
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  bool hidePassword = true;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void loginClick() {
    FocusScope.of(context).unfocus();
    authService.login(emailController.text, passwordController.text);
  }

  void deviceChangeClick() {
    FocusScope.of(context).unfocus();
    authService.requestDeviceChange(emailController.text, passwordController.text);
  }

  void quickClick(String email) {
    HapticFeedback.selectionClick();
    emailController.text = email;
    passwordController.text = quickPassword;
  }

  void serverClick(ServerSettings serverSettings) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.card,
      builder: (context) => ServerSheet(serverSettings: serverSettings),
    );
  }

  Widget emailField() {
    return TextField(
      controller: emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: [AutofillHints.username],
      style: AppText.body(16, context.colors.text),
      decoration: InputDecoration(hintText: 'Email hoặc mã số'),
    );
  }

  Widget passwordField() {
    AppColors c = context.colors;
    return TextField(
      controller: passwordController,
      obscureText: hidePassword,
      autofillHints: [AutofillHints.password],
      onSubmitted: (text) => loginClick(),
      style: AppText.body(16, c.text),
      decoration: InputDecoration(
        hintText: 'Mật khẩu',
        suffixIcon: IconButton(
          tooltip: hidePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
          onPressed: () => setState(() => hidePassword = !hidePassword),
          icon: Icon(
            hidePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: c.muted,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget deviceChangeButton() {
    if (authService.deviceChangePending) {
      return AppButton(
        label: 'Đã gửi, chờ giảng viên duyệt',
        icon: Icons.phonelink_setup_rounded,
        kind: AppButtonKind.secondary,
        loading: authService.loading,
        onTap: null,
      );
    }
    return AppButton(
      label: 'Gửi yêu cầu đổi máy',
      icon: Icons.phonelink_setup_rounded,
      kind: AppButtonKind.secondary,
      loading: authService.loading,
      onTap: deviceChangeClick,
    );
  }

  Widget quickLogin() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 28),
        Text(
          'Đăng nhập nhanh',
          style: AppText.body(13, context.colors.muted, weight: FontWeight.w600),
        ),
        SizedBox(height: 10),
        Row(
          children: [
            quickChip('Sinh viên', quickStudent),
            SizedBox(width: 10),
            quickChip('Giảng viên', quickLecturer),
          ],
        ),
      ],
    );
  }

  Widget quickChip(String label, String email) {
    AppColors c = context.colors;
    return Pressable(
      onTap: () => quickClick(email),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: AppText.body(14, c.accent, weight: FontWeight.w600)),
      ),
    );
  }

  Widget serverButton(ServerSettings serverSettings) {
    AppColors c = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => serverClick(serverSettings),
        icon: Icon(Icons.dns_outlined, size: 18, color: c.accent),
        label: Text(
          'Đổi địa chỉ máy chủ',
          style: AppText.body(14, c.accent, weight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    context.watch<AuthService>();
    ServerSettings? serverSettings = context.read<ServerSettings?>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            OfflineBanner(margin: EdgeInsets.only(bottom: 16)),
            QrLogo(size: 30),
            SizedBox(height: 44),
            Text(
              'Vào lớp,\nquét là xong.',
              style: AppText.display(38, c.text, spacing: -0.03, height: 1.05),
            ),
            SizedBox(height: 12),
            Text(
              'Đăng nhập bằng tài khoản sinh viên hoặc giảng viên.',
              style: AppText.body(15, c.muted, height: 1.4),
            ),
            SizedBox(height: 28),
            emailField(),
            SizedBox(height: 12),
            passwordField(),
            if (authService.error != '')
              Container(
                margin: EdgeInsets.only(top: 12, left: 4),
                child: Text(authService.error, style: AppText.body(14, c.danger)),
              ),
            SizedBox(height: 20),
            AppButton(label: 'Đăng nhập', loading: authService.loading, onTap: loginClick),
            if (authService.deviceBlocked)
              Container(margin: EdgeInsets.only(top: 12), child: deviceChangeButton()),
            if (!kReleaseMode) quickLogin(),
            SizedBox(height: 28),
            Text(
              'Đang kết nối máy chủ ${Parameter.baseUrl}. Mỗi tài khoản sinh viên chỉ dùng được trên một điện thoại.',
              style: AppText.body(13, c.muted, height: 1.45),
            ),
            if (serverSettings != null) serverButton(serverSettings),
          ],
        ),
      ),
    );
  }
}
