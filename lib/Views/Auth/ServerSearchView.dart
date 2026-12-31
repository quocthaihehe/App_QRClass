import 'package:flutter/material.dart';

import '../../Components/Auth/ServerSheet.dart';
import '../../Components/Common/AppButton.dart';
import '../../Components/Common/QrLogo.dart';
import '../../Utils/Network/ServerSettings.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../../Utils/Theme/ThemeController.dart';

/// Màn hiện lúc mở app, tự dò server rồi mới vào đăng nhập
class ServerSearchApp extends StatelessWidget {
  ServerSearchApp({super.key, required this.theme, required this.serverSettings});

  final ThemeController theme;
  final ServerSettings serverSettings;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QRClass',
      debugShowCheckedModeBanner: false,
      theme: theme.light,
      darkTheme: theme.dark,
      themeMode: theme.mode,
      home: ServerSearchView(serverSettings: serverSettings),
    );
  }
}

class ServerSearchView extends StatefulWidget {
  ServerSearchView({super.key, required this.serverSettings});

  final ServerSettings serverSettings;

  @override
  State<ServerSearchView> createState() {
    return _ServerSearchView();
  }
}

class _ServerSearchView extends State<ServerSearchView> {
  // Đã dò hết một lượt mà chưa thấy thì hiện thêm hướng dẫn
  bool notFound = false;

  @override
  void initState() {
    super.initState();
    searchServer();
  }

  /// Dò tới khi thấy server, nhờ vậy mở app trước hay mở server trước đều được
  Future<void> searchServer() async {
    while (mounted) {
      // Tìm thấy thì autoConnect tự mở app, màn này đóng lại
      bool found = await widget.serverSettings.autoConnect();
      if (found || !mounted) return;
      setState(() => notFound = true);
      // Nghỉ 2 giây giữa hai lượt cho đỡ tốn pin
      await Future.delayed(Duration(seconds: 2));
    }
  }

  /// Mở ô nhập địa chỉ, chỉ cần khi WiFi chặn việc dò
  void manualClick() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.card,
      builder: (context) => ServerSheet(serverSettings: widget.serverSettings),
    );
  }

  /// Dòng chữ kèm vòng xoay
  Widget searchingRow() {
    AppColors c = context.colors;
    return Row(
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
        ),
        SizedBox(width: 12),
        Expanded(child: Text('Đang kết nối với máy chủ...', style: AppText.body(16, c.text))),
      ],
    );
  }

  /// Hướng dẫn khi chưa thấy server
  Widget helpBox() {
    AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 20),
        Text(
          'Chưa kết nối được máy chủ. Mở run-server.bat trên laptop, cho điện thoại và laptop dùng chung WiFi. App sẽ tự vào khi kết nối được.',
          style: AppText.body(14, c.muted, height: 1.45),
        ),
        SizedBox(height: 20),
        AppButton(
          label: 'Nhập địa chỉ bằng tay',
          kind: AppButtonKind.secondary,
          onTap: manualClick,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(24, 28, 24, 32),
          children: [
            Align(alignment: Alignment.centerLeft, child: QrLogo(size: 30)),
            SizedBox(height: 44),
            searchingRow(),
            if (notFound) helpBox(),
          ],
        ),
      ),
    );
  }
}
