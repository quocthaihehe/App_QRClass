import 'package:flutter/material.dart';

/// App chỉ giữ hai chuyển động: đổi trang và thanh điều hướng trượt ẩn/hiện.
/// Cả hai chỉ dời vị trí, không làm mờ hay đổi độ trong suốt, nên GPU không phải vẽ lại nội dung.
class Motion {
  Motion._();

  static const Curve standard = Curves.easeOutCubic;
  static const Duration page = Duration(milliseconds: 180);
  static const Duration navSlide = Duration(milliseconds: 160);
}

/// Trang mới trượt từ phải vào, trang cũ đứng yên.
class QuickSlideTransitionsBuilder extends PageTransitionsBuilder {
  const QuickSlideTransitionsBuilder();

  static final Animatable<Offset> _slide = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Motion.standard));

  @override
  Duration get transitionDuration => Motion.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SlideTransition(position: animation.drive(_slide), child: child);
  }
}
