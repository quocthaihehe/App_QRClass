import 'package:flutter/material.dart';

import '../../Utils/Network/ServerSettings.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';

class ServerSheet extends StatefulWidget {
  ServerSheet({super.key, required this.serverSettings});

  final ServerSettings serverSettings;

  @override
  State<ServerSheet> createState() {
    return _ServerSheet();
  }
}

class _ServerSheet extends State<ServerSheet> {
  TextEditingController addressController = TextEditingController();
  bool checking = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    addressController.text = Parameter.baseUrl.replaceFirst('http://', '');
  }

  @override
  void dispose() {
    addressController.dispose();
    super.dispose();
  }

  Future<void> saveClick() async {
    setState(() {
      checking = true;
      error = '';
    });
    String result = await widget.serverSettings.connect(addressController.text);
    if (!mounted) return;
    setState(() {
      checking = false;
      error = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Địa chỉ máy chủ', style: AppText.display(22, c.text)),
          SizedBox(height: 6),
          Text(
            'App tự tìm máy chủ. Chỉ nhập khi WiFi chặn việc tìm: chép địa chỉ hiện ở cửa sổ server trên laptop.',
            style: AppText.body(14, c.muted, height: 1.4),
          ),
          SizedBox(height: 16),
          TextField(
            controller: addressController,
            keyboardType: TextInputType.url,
            autocorrect: false,
            onSubmitted: (text) => saveClick(),
            style: AppText.body(16, c.text),
            decoration: InputDecoration(hintText: '192.168.1.10:3000'),
          ),
          if (error != '')
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(error, style: AppText.body(14, c.danger, height: 1.4)),
            ),
          SizedBox(height: 18),
          AppButton(label: 'Kiểm tra và lưu', loading: checking, onTap: saveClick),
        ],
      ),
    );
  }
}
