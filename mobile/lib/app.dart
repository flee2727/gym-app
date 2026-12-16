import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'features/auth/auth_screen.dart';
import 'features/member/member_tabs_screen.dart';
import 'features/owner/owner_dashboard_screen.dart';
import 'features/staff/staff_dashboard_screen.dart';
import 'features/onboarding/onboarding_repository.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/reception/reception_dashboard_screen.dart';

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF101827);
    const cyan = Color(0xFF20C5C7);
    return MaterialApp(
      title: 'H2HFİTNESS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: cyan, brightness: Brightness.dark, surface: navy),
        scaffoldBackgroundColor: navy,
        appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white),
        inputDecorationTheme: const InputDecorationTheme(filled: true),
      ),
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
        final session = snapshot.data?.session ?? client.auth.currentSession;
        if (session == null) return const AuthScreen();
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
            if (role == 'owner') return const OwnerDashboardScreen();
            if (role == 'pt' || role == 'dietitian') {
              return StaffDashboardScreen(role: role!);
            }
            if (role == 'reception') {
              return const ReceptionDashboardScreen();
            }
            return FutureBuilder<bool>(
              future: OnboardingRepository(client).isComplete(),
              builder: (context, onboarding) {
                if (onboarding.connectionState != ConnectionState.done) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                if (onboarding.hasError) {
                  return const Scaffold(body: Center(child: Text('Üyelik bilgileri yüklenemedi. Lütfen tekrar dene.')));
                }
                return onboarding.data == true ? const MemberTabsScreen() : const OnboardingScreen();
              },
            );
          },
        );
      },
    );
  }
}
