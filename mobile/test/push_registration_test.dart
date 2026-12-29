import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/services/push_registration.dart';

class FakeTokenSource implements PushTokenSource {
  PushPermissionStatus permission = PushPermissionStatus.authorized;
  bool apns = true;
  String? token = 'token-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  int deleteCalls = 0;
  Completer<String?>? pendingToken;

  @override
  Future<PushPermissionStatus> notificationPermission() async => permission;

  @override
  Future<bool> hasApnsToken() async => apns;

  @override
  Future<String?> getToken() => pendingToken?.future ?? Future.value(token);

  @override
  Future<void> deleteToken() async {
    deleteCalls++;
  }
}

class Registration {
  Registration(this.token, this.platform, this.deviceId);
  final String token;
  final String platform;
  final String deviceId;
}

class FakeRegistrar implements PushRegistrar {
  @override
  String? currentUserId;
  final List<Registration> registrations = [];
  final List<String> unregistered = [];

  @override
  Future<void> register({
    required String token,
    required String platform,
    required String deviceId,
  }) async {
    registrations.add(Registration(token, platform, deviceId));
  }

  @override
  Future<void> unregister(String token) async {
    unregistered.add(token);
  }
}

class FakeScheduler implements PushRetryScheduler {
  Duration? delay;
  void Function()? action;
  int schedules = 0;
  int cancels = 0;

  @override
  void schedule(Duration delay, void Function() action) {
    schedules++;
    this.delay = delay;
    this.action = action;
  }

  @override
  void cancel() {
    cancels++;
    action = null;
  }

  void fire() {
    final pending = action;
    action = null;
    pending?.call();
  }
}

void main() {
  late FakeTokenSource tokens;
  late FakeRegistrar registrar;
  late FakeScheduler scheduler;
  late PushRegistrationController controller;
  const deviceId = 'device-aaaaaaaaaaaaaaaa';
  const token = 'token-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  PushRegistrationController build({bool isIos = false}) =>
      PushRegistrationController(
        tokens: tokens,
        registrar: registrar,
        deviceId: () async => deviceId,
        isIos: isIos,
        scheduler: scheduler,
      );

  setUp(() {
    tokens = FakeTokenSource();
    registrar = FakeRegistrar()..currentUserId = 'user-a';
    scheduler = FakeScheduler();
    controller = build();
    controller.attachSession('user-a');
  });

  tearDown(() => controller.dispose());

  test('registers the current token with the installation id', () async {
    await controller.sync();

    expect(registrar.registrations, hasLength(1));
    expect(registrar.registrations.single.token, token);
    expect(registrar.registrations.single.platform, 'android');
    expect(registrar.registrations.single.deviceId, deviceId);
    expect(controller.registeredToken, token);
    expect(controller.registeredUser, 'user-a');
  });

  test('uses the ios platform for Apple devices', () async {
    controller.dispose();
    controller = build(isIos: true);
    controller.attachSession('user-a');

    await controller.sync();

    expect(registrar.registrations.single.platform, 'ios');
  });

  test('denied permission never registers and never retries', () async {
    tokens.permission = PushPermissionStatus.denied;

    await controller.sync();

    expect(registrar.registrations, isEmpty);
    expect(scheduler.schedules, 0);
  });

  test('missing APNs token retries with the first backoff step', () async {
    controller.dispose();
    controller = build(isIos: true);
    controller.attachSession('user-a');
    tokens.apns = false;

    await controller.sync();

    expect(registrar.registrations, isEmpty);
    expect(scheduler.delay, const Duration(seconds: 5));

    tokens.apns = true;
    scheduler.fire();
    await Future<void>.delayed(Duration.zero);
    await controller.sync();

    expect(registrar.registrations, hasLength(1));
    expect(scheduler.cancels, greaterThanOrEqualTo(1));
  });

  test('transient failures back off and cap at five minutes', () async {
    tokens.token = null;
    final delays = <Duration>[];
    for (var i = 0; i < 7; i++) {
      await controller.sync();
      delays.add(scheduler.delay!);
    }

    expect(delays, const [
      Duration(seconds: 5),
      Duration(seconds: 15),
      Duration(seconds: 30),
      Duration(seconds: 60),
      Duration(seconds: 120),
      Duration(seconds: 300),
      Duration(seconds: 300),
    ]);
    expect(registrar.registrations, isEmpty);
  });

  test('invalid short token is not registered', () async {
    tokens.token = 'short';

    await controller.sync();

    expect(registrar.registrations, isEmpty);
    expect(scheduler.schedules, 1);
  });

  test('token refresh registers the new token and removes the old one',
      () async {
    await controller.sync();
    tokens.token = 'token-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    controller.onTokenRefreshed();
    await controller.sync();

    expect(registrar.registrations, hasLength(2));
    expect(registrar.registrations.last.token, tokens.token);
    expect(registrar.unregistered, [token]);
  });

  test('account switch rotates the token before registering the new user',
      () async {
    await controller.sync();
    registrar.currentUserId = 'user-b';
    tokens.token = 'token-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    controller.onSessionChanged('user-b');
    await controller.sync();

    expect(tokens.deleteCalls, 1);
    expect(registrar.registrations.last.token, tokens.token);
    expect(registrar.unregistered, isEmpty);
    expect(controller.registeredUser, 'user-b');
  });

  test('sign-out unregisters the device and cancels pending retries', () async {
    await controller.sync();
    tokens.token = null;
    await controller.sync();
    expect(scheduler.schedules, 1);

    await controller.unregisterBeforeSignOut();

    expect(registrar.unregistered, [token]);
    expect(tokens.deleteCalls, 1);
    expect(controller.registeredToken, isNull);
    expect(controller.registeredUser, isNull);

    scheduler.fire();
    await Future<void>.delayed(Duration.zero);
    expect(registrar.registrations, hasLength(1));
  });

  test('a session change during an in-flight sync cannot register the old user',
      () async {
    tokens.pendingToken = Completer<String?>();
    final inFlight = controller.sync();
    await Future<void>.delayed(Duration.zero);

    registrar.currentUserId = null;
    controller.onSessionChanged(null);
    tokens.pendingToken!.complete(token);
    await inFlight;
    await controller.sync();

    expect(registrar.registrations, isEmpty);
  });

  test('no registration happens without a session', () async {
    registrar.currentUserId = null;

    await controller.sync();

    expect(registrar.registrations, isEmpty);
    expect(scheduler.schedules, 0);
  });
}
