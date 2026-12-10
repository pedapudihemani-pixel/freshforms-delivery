import 'package:flutter/material.dart';

/// Tracks active routes on the Navigator stack to prevent duplicate pushes
/// and preserve navigation history accurately.
class AppRouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> _stack = <Route<dynamic>>[];

  String? get currentRouteName =>
      _stack.isNotEmpty ? _stack.last.settings.name : null;

  bool isCurrentRoute(String name) => currentRouteName == name;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    super.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    super.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final idx = oldRoute != null ? _stack.indexOf(oldRoute) : -1;
    if (idx >= 0 && newRoute != null) {
      _stack[idx] = newRoute;
    } else {
      if (oldRoute != null) _stack.remove(oldRoute);
      if (newRoute != null) _stack.add(newRoute);
    }
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

final AppRouteObserver appRouteObserver = AppRouteObserver();

/// Central navigation helper that prevents duplicate screens from being pushed
/// and ensures safe back navigation across the app.
class AppNavigator {
  AppNavigator._();

  static Future<T?> pushUnique<T>(
    BuildContext context, {
    required Widget page,
    String? routeName,
  }) {
    final name = routeName ?? page.runtimeType.toString();
    if (appRouteObserver.isCurrentRoute(name)) {
      return Future<T?>.value(null);
    }
    return Navigator.of(context).push<T>(
      SmoothPageRoute<T>(page: page, routeName: name),
    );
  }

  static Future<T?> pushUniqueWithState<T>(
    NavigatorState nav, {
    required Widget page,
    String? routeName,
  }) {
    final name = routeName ?? page.runtimeType.toString();
    if (appRouteObserver.isCurrentRoute(name)) {
      return Future<T?>.value(null);
    }
    return nav.push<T>(
      SmoothPageRoute<T>(page: page, routeName: name),
    );
  }

  static void safePop<T>(BuildContext context, [T? result]) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop<T>(result);
    }
  }
}

class SmoothPageRoute<T> extends PageRouteBuilder<T> {
  final Widget page;
  final Duration duration;

  SmoothPageRoute({
    required this.page,
    String? routeName,
    this.duration = const Duration(milliseconds: 280),
  }) : super(
          settings: RouteSettings(name: routeName ?? page.runtimeType.toString()),
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.08, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
          transitionDuration: duration,
          reverseTransitionDuration: duration,
        );
}

class FadeScalePageRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  FadeScalePageRoute({
    required this.page,
    String? routeName,
  }) : super(
          settings: RouteSettings(name: routeName ?? page.runtimeType.toString()),
          pageBuilder: (c, a, s) => page,
          transitionsBuilder: (c, a, s, ch) {
            const curve = Curves.easeOutCubic;
            final scale = Tween<double>(begin: 0.94, end: 1.0).animate(
              CurvedAnimation(parent: a, curve: curve),
            );
            return FadeTransition(
              opacity: CurvedAnimation(parent: a, curve: curve),
              child: ScaleTransition(scale: scale, child: ch),
            );
          },
          transitionDuration: const Duration(milliseconds: 300),
          barrierDismissible: false,
          opaque: true,
        );
}

class BottomUpModalRoute<T> extends PageRouteBuilder<T> {
  final Widget page;
  final Color? backgroundColor;

  BottomUpModalRoute({
    required this.page,
    String? routeName,
    this.backgroundColor,
  }) : super(
          settings: RouteSettings(name: routeName ?? page.runtimeType.toString()),
          pageBuilder: (ctx, a1, a2) => page,
          transitionsBuilder: (ctx, a1, a2, child) {
            const curve = Curves.easeOutCubic;
            final anim = CurvedAnimation(parent: a1, curve: curve);
            final slide = Tween<Offset>(
              begin: const Offset(0, 1.0),
              end: Offset.zero,
            ).animate(anim);
            final fade = Tween<double>(begin: 0, end: 1).animate(
              CurvedAnimation(
                  parent: a1,
                  curve: const Interval(0.0, 0.5, curve: Curves.easeOut)),
            );
            return SlideTransition(
              position: slide,
              child: FadeTransition(opacity: fade, child: child),
            );
          },
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          barrierColor: backgroundColor ?? Colors.black.withOpacity(0.32),
          opaque: false,
        );
}
