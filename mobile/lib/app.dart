import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/startup_splash.dart';
import 'core/notifications/push_service.dart';
import 'core/config/app_config.dart';
import 'features/auth/password_recovery.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/update_password_screen.dart';
import 'features/member/membership_access_gate.dart';
import 'features/owner/owner_dashboard_screen.dart';
import 'features/staff/staff_dashboard_screen.dart';
import 'features/onboarding/onboarding_repository.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/reception/reception_dashboard_screen.dart';
import 'features/platform_admin/platform_admin_screen.dart';
import 'core/access/role_access.dart';

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: passwordRecovery,
      builder: (context, child) {
        final phase = passwordRecovery.phase;
        final recovering = phase != RecoveryPhase.idle;
        return MaterialApp(
          key: ValueKey(recovering),
          title: 'H2HFİTNESS',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          home: switch (phase) {
            RecoveryPhase.idle => const _AppGate(),
            RecoveryPhase.verifying => const StartupSplash(),
            RecoveryPhase.required => const UpdatePasswordScreen(),
            RecoveryPhase.invalid => const UpdatePasswordScreen(invalidLink: true),
          },
        );
      },
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isConfigured) {
      return const Scaffold(
        body: Center(child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Supabase bağlantısı ayarlanmamış. Uygulamayı SUPABASE_URL ve SUPABASE_PUBLISHABLE_KEY ile başlat.'),
        )),
      );
    }
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      initialData: AuthState(AuthChangeEvent.initialSession, client.auth.currentSession),
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? client.auth.currentSession;
        if (session == null) return const AuthScreen();
        final isPlatformAdmin = session.user.appMetadata['platform_admin'] == true ||
            session.user.appMetadata['platform_admin'] == 'true';
        if (isPlatformAdmin) return const PlatformAdminScreen();
        return _SessionGate(key: ValueKey(session.user.id), userId: session.user.id);
      },
    );
  }
}

// A single profile lookup per signed-in account; token refreshes no longer
// recreate pending requests or temporarily hide the role dashboard.
class _SessionGate extends StatefulWidget {
  const _SessionGate({super.key, required this.userId});
  final String userId;

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  Future<({String? role, bool complete, String? error})>? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session ??= _loadSession();
  }

  @override
  void initState() {
    super.initState();
    PushService.instance.restore(widget.userId);
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerNotifications());
  }

  Future<void> _offerNotifications() async {
    try {
      final service = PushService.instance;
      if (!service.configured || await service.enabled(widget.userId)) return;
      final prefs = await SharedPreferences.getInstance();
      final key = 'push_prompt_seen_${widget.userId}';
      if (!mounted || prefs.getBool(key) == true) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFFFF7518)),
          title: const Text('Bildirimleri etkinleştir'),
          content: const Text('Mesajlar, randevular ve salon duyurularından haberdar ol.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Şimdi değil')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('İzin ver')),
          ],
        ),
      );
      if (!mounted || accepted == null || Supabase.instance.client.auth.currentUser?.id != widget.userId) return;
      await prefs.setBool(key, true);
      if (accepted) {
        final enabled = await service.enable();
        if (!enabled && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirimleri ayarlardan etkinleştirebilirsin.')));
        }
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bildirim kaydı tamamlanamadı. Ayarlardan tekrar deneyebilirsin.')));
    }
  }

  Future<Map<String, dynamic>?> _loadProfile() async =>
      Supabase.instance.client.from('profiles').select('role')
          .eq('id', widget.userId).maybeSingle().timeout(const Duration(seconds: 15));

  Future<bool> _loadOnboarding() {
    final future = OnboardingRepository(Supabase.instance.client).isComplete().timeout(const Duration(seconds: 15));
    // Attach an error listener immediately while the profile request is pending.
    future.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return future;
  }

  Future<({String? role, bool complete, String? error})> _loadSession() async {
    final minimum = MediaQuery.disableAnimationsOf(context)
        ? Future<void>.value()
        : Future<void>.delayed(StartupSplash.minimumDuration);
    final onboarding = _loadOnboarding();
    try {
      final profile = await _loadProfile();
      if (profile == null) {
        return (role: null, complete: false, error: 'Profil yüklenemedi.');
      }
      final role = profile['role'] as String?;
      final destination = resolveAppDestination(role: role);
      if (destination == null) {
        return (role: null, complete: false, error: 'Hesap rolü doğrulanamadı.');
      }
      if (destination != AppDestination.member) {
        return (role: role, complete: false, error: null);
      }
      try {
        return (role: role, complete: await onboarding, error: null);
      } catch (_) {
        return (role: role, complete: false, error: 'Üyelik bilgileri yüklenemedi.');
      }
    } catch (_) {
      return (role: null, complete: false, error: 'Profil yüklenemedi.');
    } finally {
      await minimum;
    }
  }

  void _retry() => setState(() => _session = _loadSession());

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({String? role, bool complete, String? error})>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const StartupSplash();
      }
      final session = snapshot.data;
      if (session == null || session.error != null) {
        return _GateStatus(message: session?.error ?? 'Profil yüklenemedi.', retry: _retry);
      }
      return switch (resolveAppDestination(role: session.role)) {
        AppDestination.owner => const OwnerDashboardScreen(),
        AppDestination.personalTrainer || AppDestination.dietitian =>
          StaffDashboardScreen(key: ValueKey(session.role), role: session.role!),
        AppDestination.reception => const ReceptionDashboardScreen(),
        AppDestination.member => session.complete
            ? const MembershipAccessGate()
            : OnboardingScreen(onCompleted: _retry),
        _ => _GateStatus(message: 'Hesap rolü doğrulanamadı.', retry: _retry),
      };
    },
  );
}

class _GateStatus extends StatelessWidget {
  const _GateStatus({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.bolt, size: 40),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        FilledButton(onPressed: retry, child: const Text('Yeniden dene')),
        TextButton(onPressed: () => signOutWithPush(Supabase.instance.client), child: const Text('Giriş ekranına dön')),
      ]),
    )),
  );
}
