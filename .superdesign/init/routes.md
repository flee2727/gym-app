# Flutter route mapping
No named URL routing. AppGate -> SessionGate -> role-specific workspace, onboarding and membership gate.
Member tabs: Ana Sayfa, Antrenman, Gelişim, Profil, Paketler. Staff: Panel, Takvim, Bildirimler. Owner: Genel, Üyelikler, İşlemler, Personel.

- Login: `mobile/lib/features/auth/auth_screen.dart` — App gate, email sign-in and links
- Member home: `mobile/lib/features/member/member_home_screen.dart` — MemberTabsScreen; compact membership and attendance
- Movement library: `mobile/lib/features/member/member_sport_features_screen.dart` — Member home / growth, MovementLibraryScreen
- Member exercise log: `mobile/lib/features/member/member_exercise_log_screen.dart` — Member home, exercise log
- PT/dietitian dashboard: `mobile/lib/features/staff/staff_dashboard_screen.dart` — App role gate, staff workspace
- PT program editor: `mobile/lib/features/staff/pt_program_editor_screen.dart` — Staff/owner push route
- Owner dashboard: `mobile/lib/features/owner/owner_dashboard_screen.dart` — App role gate, owner workspace
- Reception dashboard: `mobile/lib/features/reception/reception_dashboard_screen.dart` — App role gate, reception workspace
- PT chat: `mobile/lib/features/member/pt_messaging_screen.dart` — Staff/member, push route

## `mobile/lib/app.dart`
Root gate configuration

```dart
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
          child: Text('Supabase bağlantısı ayarlanmamış. Uygulamayı SUPABASE_URL ve SUPABASE_PUBLISHABLE_KEY ile başlat.'),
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
  late Future<Map<String, dynamic>?> _profile;
  Future<bool>? _onboarding;

  @override
  void initState() {
    super.initState();
    _profile = _loadProfile();
  }

  Future<Map<String, dynamic>?> _loadProfile() async =>
      Supabase.instance.client.from('profiles').select('role')
          .eq('id', widget.userId).maybeSingle().timeout(const Duration(seconds: 15));

  void _retry() => setState(() {
    _profile = _loadProfile();
    _onboarding = null;
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _profile,
    builder: (context, profile) {
      if (profile.connectionState != ConnectionState.done) {
        return const _GateStatus(message: 'Hesabın doğrulanıyor…');
      }
      if (profile.hasError || profile.data == null) {
        return _GateStatus(message: 'Profil yüklenemedi.', retry: _retry);
      }
      final role = profile.data!['role'] as String?;
      final destination = resolveAppDestination(role: role);
      if (destination == null) {
        return _GateStatus(message: 'Hesap rolü doğrulanamadı.', retry: _retry);
      }
      if (destination == AppDestination.owner) return const OwnerDashboardScreen();
      if (destination == AppDestination.personalTrainer || destination == AppDestination.dietitian) {
        return StaffDashboardScreen(key: ValueKey(role), role: role!);
      }
      if (destination == AppDestination.reception) return const ReceptionDashboardScreen();
      final client = Supabase.instance.client;
      return FutureBuilder<bool>(
        future: _onboarding ??= OnboardingRepository(client).isComplete().timeout(const Duration(seconds: 15)),
        builder: (context, onboarding) {
          if (onboarding.connectionState != ConnectionState.done) {
            return const _GateStatus(message: 'Üyelik bilgilerin hazırlanıyor…');
          }
          if (onboarding.hasError) {
            return _GateStatus(message: 'Üyelik bilgileri yüklenemedi.', retry: _retry);
          }
          return onboarding.data == true ? const MembershipAccessGate() : const OnboardingScreen();
        },
      );
    },
  );
}

class _GateStatus extends StatelessWidget {
  const _GateStatus({required this.message, this.retry});
  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.bolt, size: 40),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        if (retry == null) const CircularProgressIndicator()
        else ...[
          FilledButton(onPressed: retry, child: const Text('Yeniden dene')),
          TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: const Text('Giriş ekranına dön')),
        ],
      ]),
    )),
  );
}
```

## `mobile/lib/core/access/role_access.dart`
Role permission routing

```dart
enum AppDestination {
  platformAdmin,
  owner,
  personalTrainer,
  dietitian,
  reception,
  member,
}

const supportedAppRoles = <String>{
  'owner',
  'pt',
  'dietitian',
  'reception',
  'member',
};

bool isSupportedAppRole(String? role) => supportedAppRoles.contains(role);

bool isStaffAppRole(String? role) =>
    role == 'owner' || role == 'pt' || role == 'dietitian' || role == 'reception';

AppDestination? resolveAppDestination({
  required String? role,
  bool isPlatformAdmin = false,
}) {
  if (isPlatformAdmin) return AppDestination.platformAdmin;
  return switch (role) {
    'owner' => AppDestination.owner,
    'pt' => AppDestination.personalTrainer,
    'dietitian' => AppDestination.dietitian,
    'reception' => AppDestination.reception,
    'member' => AppDestination.member,
    _ => null,
  };
}
```

## `mobile/lib/features/member/member_tabs_screen.dart`
Member tab route mapping

```dart
import 'package:flutter/material.dart';
import 'member_home_screen.dart';
import 'member_workout_screen.dart';
import 'member_sport_features_screen.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'member_profile_screen.dart';
import 'member_pricing_screen.dart';

class MemberTabsScreen extends StatefulWidget {
  const MemberTabsScreen({super.key});
  @override
  State<MemberTabsScreen> createState() => _MemberTabsScreenState();
}
class _MemberTabsScreenState extends State<MemberTabsScreen> {
  int _index = 0;
  final _visited = <int>{0};
  static const _pages = [
    MemberHomeScreen(),
    MemberWorkoutScreen(),
    MemberGrowthHubScreen(),
    MemberProfileScreen(),
    MemberPricingScreen(),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: _index, children: List.generate(_pages.length, (i) => _visited.contains(i) ? _pages[i] : const SizedBox.shrink())),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: _index,
      onSelected: (value) => setState(() { _index = value; _visited.add(value); }),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Ana Sayfa'),
        NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Antrenman'),
        NavigationDestination(icon: Icon(Icons.insights), selectedIcon: Icon(Icons.insights), label: 'Gelişim'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        NavigationDestination(icon: Icon(Icons.sell_outlined), selectedIcon: Icon(Icons.sell), label: 'Paketler'),
      ],
    ),
  );
}
```
