import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/config/app_config.dart';
import 'features/auth/auth_repository.dart';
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
import 'core/widgets/motion_feedback.dart';

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'H2HFİTNESS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const _AppGate(),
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
          child: Text('Supabase bağlantısı ayarlanmamış. Uygulamayı SUPABASE_URL ve SUPABASE_ANON_KEY ile başlat.'),
        )),
      );
    }
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      initialData: AuthState(AuthChangeEvent.initialSession, client.auth.currentSession),
      builder: (context, snapshot) {
        if (AuthRepository.passwordRecoveryPending) {
          return const UpdatePasswordScreen();
        }
        final session = snapshot.data?.session ?? client.auth.currentSession;
        if (session == null) return const AnimatedEntrance(child: AuthScreen());
        final isPlatformAdmin = session.user.appMetadata['platform_admin'] == true ||
            session.user.appMetadata['platform_admin'] == 'true';
        if (isPlatformAdmin) return const AnimatedEntrance(child: PlatformAdminScreen());
        return FutureBuilder<Map<String, dynamic>?>(
          future: client.from('profiles').select('role').eq('id', session.user.id).maybeSingle(),
          builder: (context, profile) {
            if (profile.connectionState != ConnectionState.done) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (profile.hasError || profile.data == null) {
              return const Scaffold(body: Center(child: Text('Profil yüklenemedi. Veritabanı kurulumunu kontrol et.')));
            }
            final role = profile.data!['role'] as String?;
            final destination = resolveAppDestination(role: role);
            if (destination == null) {
              return const Scaffold(body: Center(child: Text('Hesap rolü tanınmıyor. Erişim güvenlik nedeniyle durduruldu.')));
            }
            if (destination == AppDestination.owner) return const AnimatedEntrance(child: OwnerDashboardScreen());
            if (destination == AppDestination.personalTrainer || destination == AppDestination.dietitian) {
              return AnimatedEntrance(child: StaffDashboardScreen(role: role!));
            }
            if (destination == AppDestination.reception) return const AnimatedEntrance(child: ReceptionDashboardScreen());
            return FutureBuilder<bool>(
              future: OnboardingRepository(client).isComplete(),
              builder: (context, onboarding) {
                if (onboarding.connectionState != ConnectionState.done) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                if (onboarding.hasError) {
                  return const Scaffold(body: Center(child: Text('Üyelik bilgileri yüklenemedi. Lütfen tekrar dene.')));
                }
                return AnimatedEntrance(child: onboarding.data == true ? const MembershipAccessGate() : const OnboardingScreen());
              },
            );
          },
        );
      },
    );
  }
}
