import 'package:flutter/widgets.dart';

/// Đưa hàm "về thẻ trước" từ khung chung (shell_screen.dart) xuống nút quay lại của từng thẻ.
class TabBack extends InheritedWidget {
  const TabBack({super.key, required this.goBack, required super.child});

  final VoidCallback? goBack; // null: chưa có thẻ nào trước đó

  /// Lấy hàm quay lại. Trả về null nếu không có thẻ trước, hoặc màn hình không nằm trong thẻ.
  static VoidCallback? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<TabBack>()?.goBack;
  }

  /// Chỉ vẽ lại các nút khi chuyển giữa "có thẻ trước" và "không có thẻ trước".
  @override
  bool updateShouldNotify(TabBack oldWidget) => (goBack == null) != (oldWidget.goBack == null);
}
