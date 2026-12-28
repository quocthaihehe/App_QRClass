import 'package:flutter/material.dart';

import '../../data/remote/demo_api.dart';

/// Hiện một câu thông báo nhanh ở cuối màn hình rồi tự biến mất.
void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar(); // ẩn thông báo cũ nếu còn
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: const Duration(milliseconds: 2400),
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 110), // nằm phía trên thanh điều hướng
    ),
  );
}

/// Chạy [action] rồi thông báo kết quả.
/// [action] trả về câu cần hiện; nếu máy chủ báo lỗi thì hiện câu báo lỗi.
Future<void> runWithToast(BuildContext context, Future<String> Function() action) async {
  String message;
  try {
    message = await action();
  } on AppException catch (e) {
    message = e.message;
  }
  if (context.mounted) showToast(context, message); // màn hình còn mở mới hiện
}
