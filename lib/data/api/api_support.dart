import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/utils/format.dart';
import '../repositories/repositories.dart';

String dayParam(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

List<Map<String, dynamic>> listOf(dynamic data) =>
    (data as List).map((e) => (e as Map).cast<String, dynamic>()).toList();

Map<String, dynamic> mapOf(dynamic data) => (data as Map).cast<String, dynamic>();

/// Một ChangeNotifier công khai hàm báo thay đổi, dùng làm `changes` cho repository.
class Changes extends ChangeNotifier {
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _later;

  void ping() {
    _later?.cancel();
    _later = null;
    _last = DateTime.now();
    notifyListeners();
  }

  /// Báo ngay nếu lần trước đã cách đây hơn [gap], còn không thì gộp lại và báo một lần khi đủ [gap].
  void pingThrottled(Duration gap) {
    if (_later != null) return;
    final wait = gap - DateTime.now().difference(_last);
    if (wait <= Duration.zero) {
      ping();
    } else {
      _later = Timer(wait, ping);
    }
  }

  @override
  void dispose() {
    _later?.cancel();
    super.dispose();
  }
}

/// Gọi server và đổi [ApiException] thành [AttendanceException] mà ViewModel hiểu.
Future<T> guard<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on ApiException catch (e) {
    throw AttendanceException(e.message, code: e.code);
  }
}
