import 'package:flutter/material.dart';

/// Smooth fade + gentle upward slide transition for named routes.
class FadeSlidePageRoute<T> extends PageRouteBuilder<T> {
  FadeSlidePageRoute({
    super.settings,
    required this.builder,
    Duration duration = const Duration(milliseconds: 280),
  }) : super(
         transitionDuration: duration,
         reverseTransitionDuration: duration,
         pageBuilder:
             (
               BuildContext context,
               Animation<double> animation,
               Animation<double> secondaryAnimation,
             ) => builder(context),
         transitionsBuilder: (
           BuildContext context,
           Animation<double> animation,
           Animation<double> secondaryAnimation,
           Widget child,
         ) {
           final CurvedAnimation curved = CurvedAnimation(
             parent: animation,
             curve: Curves.easeOutCubic,
             reverseCurve: Curves.easeInCubic,
           );

           return FadeTransition(
             opacity: curved,
             child: SlideTransition(
               position: Tween<Offset>(
                 begin: const Offset(0, 0.04),
                 end: Offset.zero,
               ).animate(curved),
               child: child,
             ),
           );
         },
       );

  final WidgetBuilder builder;
}
