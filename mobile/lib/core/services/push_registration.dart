import 'dart:async';

/// Notification authorization states that affect device registration.
enum PushPermissionStatus { authorized, provisional, denied, notDetermined }

/// Narrow view over the platform push SDK so registration logic is testable.
abstract class PushTokenSource {
  Future<PushPermissionStatus> notificationPermission();
  Future<bool> hasApnsToken();
  Future<String?> getToken();
  Future<void> deleteToken();
}

/// Server-side device registration boundary.
abstract class PushRegistrar {
  String? get currentUserId;
  Future<void> register({
    required String token,
    required String platform,
    required String deviceId,
  });
  Future<void> unregister(String token);
}

/// Injectable timer so backoff can be asserted without waiting.
abstract class PushRetryScheduler {
  void schedule(Duration delay, void Function() action);
  void cancel();
}

class TimerPushRetryScheduler implements PushRetryScheduler {
  Timer? _timer;

  @override
  void schedule(Duration delay, void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  @override
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}

class PushRegistrationController {
  PushRegistrationController({
    required PushTokenSource tokens,
    required PushRegistrar registrar,
    required Future<String> Function() deviceId,
    required bool isIos,
    PushRetryScheduler? scheduler,
    this.onDiagnostic,
  })  : _tokens = tokens,
        _registrar = registrar,
        _deviceId = deviceId,
        _isIos = isIos,
        _scheduler = scheduler ?? TimerPushRetryScheduler();

  static const _backoffSeconds = [5, 15, 30, 60, 120, 300];
  static const _minTokenLength = 20;
  static const _maxTokenLength = 4096;

  final PushTokenSource _tokens;
  final PushRegistrar _registrar;
  final Future<String> Function() _deviceId;
  final bool _isIos;
  final PushRetryScheduler _scheduler;
  final void Function(String message)? onDiagnostic;

  Future<void> _queue = Future<void>.value();
  String? _registeredToken;
  String? _registeredUser;
  String? _sessionUser;
  bool _signingOut = false;
  bool _rotateToken = false;
  int _sessionEpoch = 0;
  int _failures = 0;
  bool _disposed = false;

  String? get registeredToken => _registeredToken;
  String? get registeredUser => _registeredUser;

  /// Must be called once with the current session user before the first sync.
  void attachSession(String? userId) {
    _sessionUser = userId;
  }

  void onSessionChanged(String? nextUserId) {
    final previous = _sessionUser;
    if (previous != nextUserId) _sessionEpoch++;
    if (previous != null && previous != nextUserId) _rotateToken = true;
    _sessionUser = nextUserId;
    if (nextUserId == null) {
      _scheduler.cancel();
      _failures = 0;
      _registeredToken = null;
      _registeredUser = null;
      _signingOut = false;
      return;
    }
    _signingOut = false;
    unawaited(sync());
  }

  void onTokenRefreshed() => unawaited(sync());

  void onAppResumed() => unawaited(sync());

  Future<void> sync() {
    if (_disposed) return Future<void>.value();
    _queue = _queue.then((_) => _sync()).catchError((Object error) {
      _diagnostic('Push sync failed: ${error.runtimeType}');
      _scheduleRetry();
    });
    return _queue;
  }

  Future<void> _sync() async {
    if (_disposed || _signingOut) return;
    final uid = _registrar.currentUserId;
    if (uid == null) return;

    final permission = await _tokens.notificationPermission();
    if (permission != PushPermissionStatus.authorized &&
        permission != PushPermissionStatus.provisional) {
      // Denied or undetermined permission needs a user action, not a retry.
      return;
    }

    if (_isIos && !await _tokens.hasApnsToken()) {
      _scheduleRetry();
      return;
    }

    final epoch = _sessionEpoch;
    if (_rotateToken) {
      await _tokens.deleteToken();
      if (!_isCurrent(epoch, uid)) return;
      _rotateToken = false;
    }

    final token = await _tokens.getToken();
    if (!_isCurrent(epoch, uid)) return;
    if (token == null ||
        token.length < _minTokenLength ||
        token.length > _maxTokenLength) {
      _scheduleRetry();
      return;
    }

    if (_registeredToken == token && _registeredUser == uid) {
      _failures = 0;
      _scheduler.cancel();
      return;
    }

    final deviceId = await _deviceId();
    if (!_isCurrent(epoch, uid)) return;

    await _registrar.register(
      token: token,
      platform: _isIos ? 'ios' : 'android',
      deviceId: deviceId,
    );
    if (!_isCurrent(epoch, uid)) {
      _rotateToken = true;
      return;
    }

    final previousToken = _registeredToken;
    if (previousToken != null &&
        previousToken != token &&
        _registeredUser == uid) {
      await _registrar.unregister(previousToken);
    }
    _registeredToken = token;
    _registeredUser = uid;
    _failures = 0;
    _scheduler.cancel();
  }

  bool _isCurrent(int epoch, String uid) =>
      !_disposed &&
      !_signingOut &&
      epoch == _sessionEpoch &&
      _registrar.currentUserId == uid;

  void _scheduleRetry() {
    if (_disposed || _signingOut || _registrar.currentUserId == null) return;
    final index = _failures.clamp(0, _backoffSeconds.length - 1);
    final seconds = _backoffSeconds[index];
    _failures++;
    _scheduler.schedule(Duration(seconds: seconds), () {
      if (!_disposed) unawaited(sync());
    });
  }

  Future<void> unregisterBeforeSignOut() async {
    if (_disposed) return;
    _signingOut = true;
    _scheduler.cancel();
    _failures = 0;
    await _queue;
    try {
      final uid = _registrar.currentUserId;
      final token = _registeredToken ?? await _tokens.getToken();
      if (uid != null && token != null) {
        await _registrar.unregister(token);
      }
    } catch (error) {
      _diagnostic('Push device removal failed: ${error.runtimeType}');
    }
    try {
      await _tokens.deleteToken();
    } catch (error) {
      _diagnostic('Push token removal failed: ${error.runtimeType}');
    }
    _registeredToken = null;
    _registeredUser = null;
    _sessionEpoch++;
  }

  void dispose() {
    _disposed = true;
    _scheduler.cancel();
  }

  void _diagnostic(String message) => onDiagnostic?.call(message);
}
