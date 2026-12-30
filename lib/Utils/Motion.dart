import 'package:flutter/material.dart';

class Motion {
  Motion._();

  static const Curve standard = Curves.easeOutCubic;
  static const Duration page = Duration(milliseconds: 180);
  static const Duration navSlide = Duration(milliseconds: 160);
}

class QuickSlideTransitionsBuilder extends PageTransitionsBuilder {
  QuickSlideTransitionsBuilder();

  Animatable<Offset> _slide = Tween<Offset>(
    begin: Offset(1, 0),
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
