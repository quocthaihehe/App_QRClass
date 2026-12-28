import 'package:flutter/foundation.dart';

/// "Chuông báo" chung của app.
///
/// Repository gọi [changed] sau khi sửa dữ liệu trên máy chủ. Các ViewModel đang
/// lắng nghe sẽ tải lại, nhờ đó mọi màn hình luôn hiện dữ liệu mới.
class DataNotifier extends ChangeNotifier {
  void changed() => notifyListeners();
}
