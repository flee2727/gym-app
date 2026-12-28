import 'package:flutter/material.dart';

/// Returns only once the dialog overlay is removed, so the calling form can
/// safely dispose controllers it owns after the result is received.
Future<T?> showSettledDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = _SettledDialogRoute<T>(
    context: context,
    builder: builder,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    reduceMotion: MediaQuery.disableAnimationsOf(context),
  );
  final result = await navigator.push(route);
  await route.completed;
  return result;
}

class _SettledDialogRoute<T> extends DialogRoute<T> {
  _SettledDialogRoute({
    required super.context,
    required super.builder,
    required super.themes,
    required this.reduceMotion,
  });

  final bool reduceMotion;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 160);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion || MediaQuery.disableAnimationsOf(context)) return child;
    final progress = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween<double>(begin: 0.96, end: 1)),
        child: child,
      ),
    );
  }
}
