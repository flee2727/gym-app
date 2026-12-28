import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'startup_splash.dart';

class _StartupStatus extends InheritedWidget {
  const _StartupStatus({
    required this.onReadyChanged,
    required super.child,
  });

  final ValueChanged<bool> onReadyChanged;

  @override
  bool updateShouldNotify(_StartupStatus oldWidget) =>
      onReadyChanged != oldWidget.onReadyChanged;
}

class StartupDestination extends StatefulWidget {
  const StartupDestination({super.key, required this.child}) : ready = true;

  const StartupDestination.loading({super.key})
      : ready = false,
        child = const StartupSplash(animate: false);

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

  void _onRouteReadyChanged(bool ready) {
    if (_routeReady == ready) return;
    setState(() {
      _routeReady = ready;
      if (!ready) _introComplete = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final showSplash = widget.app == null || !_routeReady || !_introComplete;
    if (!showSplash && widget.onShown != null) {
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
              excluding: showSplash,
              child: ExcludeFocus(
                excluding: showSplash,
                child: IgnorePointer(
                  ignoring: showSplash,
                  child: _StartupStatus(
                    onReadyChanged: _onRouteReadyChanged,
                    child: app,
                  ),
                ),
              ),
            ),
          ),
        if (showSplash)
          MaterialApp(
            key: const ValueKey('startup'),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.warm,
            home: StartupSplash(
              message: widget.error,
              onIntroComplete: () => setState(() => _introComplete = true),
            ),
          ),
      ],
    );
  }
}
