import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'startup_splash.dart';

class _StartupStatus extends InheritedWidget {
  const _StartupStatus({
    required this.onReadyChanged,
    required this.canInteract,
    required super.child,
  });

  final ValueChanged<bool> onReadyChanged;
  final bool canInteract;

  @override
  bool updateShouldNotify(_StartupStatus oldWidget) =>
      onReadyChanged != oldWidget.onReadyChanged ||
      canInteract != oldWidget.canInteract;
}

class StartupDestination extends StatefulWidget {
  const StartupDestination({super.key, required this.child}) : ready = true;

  const StartupDestination.loading({super.key})
      : ready = false,
        child = const StartupSplash(animate: false);

  static bool canInteractOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_StartupStatus>()
          ?.canInteract ??
      true;

  final bool ready;
  final Widget child;

  @override
  State<StartupDestination> createState() => _StartupDestinationState();
}

class _StartupDestinationState extends State<StartupDestination> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportStatus();
  }

  @override
  void didUpdateWidget(StartupDestination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready != oldWidget.ready) _reportStatus();
  }

  void _reportStatus() {
    final status = context.dependOnInheritedWidgetOfExactType<_StartupStatus>();
    if (status == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) status.onReadyChanged(widget.ready);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ready &&
        context.dependOnInheritedWidgetOfExactType<_StartupStatus>() != null) {
      return const SizedBox.expand();
    }
    return widget.child;
  }
}

class StartupPresentation extends StatefulWidget {
  const StartupPresentation({
    super.key,
    required this.app,
    this.error,
    this.onShown,
  });

  final Widget? app;
  final String? error;
  final VoidCallback? onShown;

  @override
  State<StartupPresentation> createState() => _StartupPresentationState();
}

class _StartupPresentationState extends State<StartupPresentation> {
  var _introComplete = false;
  var _routeReady = false;
  var _keepSplash = true;
  var _introCycle = 0;

  void _onRouteReadyChanged(bool ready) {
    if (_routeReady == ready) return;
    setState(() {
      _routeReady = ready;
      if (!ready) {
        if (_introComplete) _introCycle++;
        _introComplete = false;
        _keepSplash = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final showSplash = widget.app == null || !_routeReady || !_introComplete;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ??
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
            .disableAnimations;
    final renderSplash = showSplash || (_keepSplash && !reducedMotion);
    if (!renderSplash && widget.onShown != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _routeReady && _introComplete) widget.onShown?.call();
      });
    }
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        if (widget.app case final app?)
          KeyedSubtree(
            key: const ValueKey('app'),
            child: ExcludeSemantics(
              excluding: renderSplash,
              child: ExcludeFocus(
                excluding: renderSplash,
                child: IgnorePointer(
                  ignoring: renderSplash,
                  child: _StartupStatus(
                    onReadyChanged: _onRouteReadyChanged,
                    canInteract: !renderSplash,
                    child: app,
                  ),
                ),
              ),
            ),
          ),
        if (renderSplash)
          AnimatedOpacity(
            key: const ValueKey('startup'),
            opacity: showSplash ? 1 : 0,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeInOut,
            onEnd: () {
              if (_routeReady && _introComplete && widget.app != null) {
                setState(() => _keepSplash = false);
              }
            },
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.warm,
              home: StartupSplash(
                key: ValueKey(_introCycle),
                message: widget.error,
                onIntroComplete: () => setState(() => _introComplete = true),
              ),
            ),
          ),
      ],
    );
  }
}
