import 'package:flutter/foundation.dart';

/// App có đang hiện trên màn hình không. Các bộ đếm hỏi server nghỉ khi app nằm nền.
class AppActivity {
  AppActivity._();

  static final ValueNotifier<bool> foreground = ValueNotifier<bool>(true);
}
