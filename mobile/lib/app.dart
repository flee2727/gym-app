import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/services/push_navigation.dart';
import 'core/config/app_config.dart';
import 'features/auth/password_recovery.dart';
import 'features/member/membership_access_gate.dart';
import 'features/platform_admin/platform_admin_screen.dart';
import 'core/widgets/startup_splash.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/update_password_screen.dart';
import 'features/owner/owner_dashboard_screen.dart';
import 'features/staff/staff_dashboard_screen.dart';
import 'features/onboarding/onboarding_repository.dart';
import 'features/onboarding/member_birth_date_gate.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/reception/reception_dashboard_screen.dart';

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: passwordRecovery,
      builder: (context, child) {
        final phase = passwordRecovery.phase;
        final idle = phase == RecoveryPhase.idle;
        return MaterialApp(
          key: ValueKey(idle),
          navigatorKey: idle ? PushNavigation.navigator : null,
          scaffoldMessengerKey: idle ? PushNavigation.messenger : null,
          title: 'H2HFİTNESS',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.warm,
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: switch (phase) {
            RecoveryPhase.idle => const _AppGate(),
            RecoveryPhase.verifying => const StartupSplash(animate: false),
            RecoveryPhase.required => const UpdatePasswordScreen(),
            RecoveryPhase.invalid => const UpdatePasswordScreen(invalidLink: true),
          },
        );
      },
    );
  }
}

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isConfigured) {
      return const Scaffold(
        body: Center(child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Supabase bağlantısı ayarlanmamış. Uygulamayı SUPABASE_URL ve SUPABASE_ANON_KEY ile başlat.'),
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
        final platformAdmin = session.user.appMetadata['platform_admin'];
        if (platformAdmin == true || platformAdmin == 'true') {
          return const PlatformAdminScreen();
        }
        return FutureBuilder<Map<String, dynamic>?>(
          key: ValueKey(session.user.id),
          future: client.from('profiles').select('role').eq('id', session.user.id).maybeSingle(),
          builder: (context, profile) {
            // Keep the current member form mounted during same-account refreshes.
            if (!profile.hasData && profile.connectionState != ConnectionState.done) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (profile.hasError || profile.data == null) {
              return const Scaffold(body: Center(child: Text('Profil yüklenemedi. Veritabanı kurulumunu kontrol et.')));
            }
            final role = profile.data!['role'] as String?;
            if (role == 'owner') return const OwnerDashboardScreen();
            if (role == 'pt' || role == 'dietitian') {
              return StaffDashboardScreen(role: role!);
            }
            if (role == 'reception') {
              return const ReceptionDashboardScreen();
            }
            if (role != 'member') {
              return const Scaffold(body: Center(child: Text('Hesap rolü doğrulanamadı.')));
            }
            final repository = OnboardingRepository(client);
            return MemberBirthDateGate(
              key: ValueKey(session.user.id),
              loadSaved: repository.hasBirthDate,
              saveDate: repository.saveBirthDate,
              onSignOut: () => AuthRepository(client).signOut(),
              child: _MemberOnboarding(
                repository: repository,
                onCompleted: () => setState(() {}),
              ),
            );
          },
        );
      },
    );
  }
}

class _MemberOnboarding extends StatelessWidget {
  const _MemberOnboarding({required this.repository, required this.onCompleted});
  final OnboardingRepository repository;
  final VoidCallback onCompleted;

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
      future: repository.isComplete(),
      builder: (context, onboarding) {
        if (onboarding.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (onboarding.hasError) {
          return const Scaffold(body: Center(child: Text('Üyelik bilgileri yüklenemedi. Lütfen tekrar dene.')));
        }
        return onboarding.data == true
            ? const MembershipAccessGate()
            : OnboardingScreen(onCompleted: onCompleted);
      },
    );
}
