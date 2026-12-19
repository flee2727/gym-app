# Flutter shared layouts
No web URL routing; runtime role gates and Navigator.

## `mobile/lib/app.dart`
Root MaterialApp and session routing.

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

## `mobile/lib/features/member/membership_access_gate.dart`
Membership access gate.

```dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import 'member_tabs_screen.dart';

class MembershipAccessGate extends StatefulWidget {
  const MembershipAccessGate({super.key});

  @override
  State<MembershipAccessGate> createState() => _MembershipAccessGateState();
}

class _MembershipAccessGateState extends State<MembershipAccessGate> {
  late Future<bool> _access;

  @override
  void initState() {
    super.initState();
    _access = _hasActiveMembership();
  }

  Future<bool> _hasActiveMembership() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return false;
    final now = DateTime.now().toUtc().toIso8601String();
    final row = await client.from('memberships')
        .select('id')
        .eq('member_id', userId)
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now)
        .limit(1)
        .maybeSingle();
    return row != null;
  }

  void _retry() {
    setState(() {
      _access = _hasActiveMembership();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _access,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 42),
              const SizedBox(height: 12),
              const Text('Üyelik doğrulanamadı. Güvenlik nedeniyle üye alanı açılmadı.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _retry, child: const Text('Tekrar dene')),
            ]),
          )),
        );
      }
      if (snapshot.data == true) return const MemberTabsScreen();
      return ExpiredMembershipScreen(onMembershipUpdated: _retry);
    },
  );
}

class ExpiredMembershipScreen extends StatefulWidget {
  const ExpiredMembershipScreen({super.key, required this.onMembershipUpdated});
  final VoidCallback onMembershipUpdated;

  @override
  State<ExpiredMembershipScreen> createState() => _ExpiredMembershipScreenState();
}

class _ExpiredMembershipScreenState extends State<ExpiredMembershipScreen> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _packages;
  late Future<String?> _phone;

  @override
  void initState() {
    super.initState();
    _packages = _loadPackages();
    _phone = _loadPhone();
  }

  Future<List<Map<String, dynamic>>> _loadPackages() async {
    final rows = await _client.from('membership_packages')
        .select('id,name,duration_days,price')
        .eq('active', true)
        .order('price');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<String?> _loadPhone() async {
    final rows = await _client.from('gym_settings')
        .select('contact_phone')
        .not('contact_phone', 'is', null)
        .limit(1);
    if (rows.isEmpty) return null;
    final phone = rows.first['contact_phone'] as String?;
    return phone?.trim().isEmpty == true ? null : phone?.trim();
  }

  Future<void> _callGym(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('ÜYELİK BİLGİLERİ'),
      actions: [IconButton(
        tooltip: 'Üyeliği yeniden kontrol et',
        onPressed: widget.onMembershipUpdated,
        icon: const Icon(Icons.refresh),
      )],
    ),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.surfaceBorder),
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline, color: AppTheme.lime, size: 32),
          SizedBox(height: 12),
          Text('Üyeliğin şu anda aktif değil.', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          SizedBox(height: 8),
          Text('Üyelik yenilenene kadar uygulamanın üye özellikleri, dersler, rezervasyonlar ve mesajlaşma alanı kapalıdır. Aşağıda yalnızca paket fiyatları ve salon iletişim bilgisi bulunur.', style: TextStyle(color: AppTheme.muted, height: 1.45)),
        ]),
      ),
      const SizedBox(height: 22),
      Text('ÜYELİK PAKETLERİ', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.lime, fontWeight: FontWeight.w900)),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _packages,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
          if (snapshot.hasError) return const Text('Paket fiyatları şu anda yüklenemiyor.');
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const Text('Henüz yayınlanmış üyelik paketi yok. Salonla iletişime geçebilirsin.');
          return Column(children: rows.map((row) => Card(child: ListTile(
            leading: const Icon(Icons.card_membership, color: AppTheme.lime),
            title: Text(row['name']?.toString() ?? 'Üyelik paketi'),
            subtitle: Text('${row['duration_days']} gün'),
            trailing: Text('₺${(row['price'] as num?)?.toStringAsFixed(2) ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w900)),
          ))).toList());
        },
      ),
      const SizedBox(height: 18),
      FutureBuilder<String?>(
        future: _phone,
        builder: (context, snapshot) {
          final phone = snapshot.data;
          return Card(child: ListTile(
            leading: const Icon(Icons.call, color: AppTheme.lime),
            title: const Text('Salon iletişim numarası'),
            subtitle: Text(snapshot.connectionState != ConnectionState.done
              ? 'Yükleniyor…'
              : snapshot.hasError ? 'İletişim bilgisi yüklenemedi.' : phone ?? 'Salon henüz telefon numarası eklemedi.'),
            trailing: phone == null ? null : IconButton(
              tooltip: 'Salonu ara',
              onPressed: () => _callGym(phone),
              icon: const Icon(Icons.phone_forwarded),
            ),
          ));
        },
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: widget.onMembershipUpdated,
        icon: const Icon(Icons.refresh),
        label: const Text('Üyeliğimi yeniledim, tekrar kontrol et'),
      ),
    ]),
  );
}
```

## `mobile/lib/features/member/member_tabs_screen.dart`
Member indexed stack and bottom navigation.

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

## `mobile/lib/core/widgets/role_navigation_bar.dart`
Shared bottom navigation.

```dart
import 'package:flutter/material.dart';

class RoleNavigationBar extends StatelessWidget {
  const RoleNavigationBar({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int currentIndex;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => NavigationBar(
    height: 68,
    labelBehavior: destinations.length >= 5 && MediaQuery.sizeOf(context).width < 430
      ? NavigationDestinationLabelBehavior.onlyShowSelected
      : NavigationDestinationLabelBehavior.alwaysShow,
    selectedIndex: currentIndex,
    onDestinationSelected: onSelected,
    destinations: destinations,
  );
}
```

## `mobile/lib/features/staff/staff_dashboard_screen.dart`
Role workspace and its navigation.

```dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'pt_program_editor_screen.dart';
import 'weekly_service_plan_screen.dart';
import 'pt_appointments_screen.dart';
import 'dietitian_plan_editor_screen.dart';
import 'dietitian_plan_history_screen.dart';
import 'pt_member_progress_screen.dart';
import 'staff_availability_manage_screen.dart';
import '../member/member_notifications_screen.dart';
import '../member/pt_messaging_screen.dart';
import '../community/community_hub_screen.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({
    super.key,
    required this.role,
    this.studentsLoader,
    this.programsLoader,
    this.presenceLoader,
    this.presenceAction,
  });
  final String role;
  final Future<List<Map<String, dynamic>>> Function()? studentsLoader;
  final Future<List<Map<String, dynamic>>> Function()? programsLoader;
  final Future<Map<String, dynamic>?> Function()? presenceLoader;
  final Future<void> Function(bool currentlyPresent)? presenceAction;
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _students;
  late Future<List<Map<String, dynamic>>> _programs;
  late Future<Map<String, dynamic>?> _presence;
  bool _presenceBusy = false;
  String? _presenceMessage;
  bool _assignmentBusy = false;
  final _expandedStudents = <String>{};
  static const _requestTimeout = Duration(seconds: 15);
  
  Future<T> _request<T>(Future<T> Function() load) {
    final future = Future<T>.sync(load).timeout(_requestTimeout);
    // Keep errors handled even when a lazy ListView section is offscreen.
    future.then<void>((_) {}, onError: (Object _) {});
    return future;
  }

  Future<List<Map<String, dynamic>>> _studentsRequest() =>
      _request(widget.studentsLoader ?? _loadStudents);
  Future<List<Map<String, dynamic>>> _programsRequest() =>
      _request(widget.programsLoader ?? _loadPrograms);
  Future<Map<String, dynamic>?> _presenceRequest() =>
      _request(widget.presenceLoader ?? _loadPresence);

  Future<void> _refreshPanel() async {
    if (!mounted) return;
    setState(() {
      _students = _studentsRequest();
      _programs = _programsRequest();
      _presence = _presenceRequest();
    });
    // Each section reports its own errors; refreshing must not throw.
    await Future.wait<void>([
      _students.then<void>((_) {}, onError: (Object _) {}),
      _programs.then<void>((_) {}, onError: (Object _) {}),
      _presence.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  bool get _isPt => widget.role == 'pt';

  @override
  void initState() {
    super.initState();
    _students = _studentsRequest();
    _programs = _programsRequest();
    _presence = _presenceRequest();
  }

  Future<Map<String, dynamic>?> _loadPresence() async {
    if (!_isPt) return null;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) throw StateError('Oturum bulunamadı');
    return Supabase.instance.client.from('staff_presence')
        .select('id,checked_in_at')
        .eq('staff_id', userId)
        .isFilter('checked_out_at', null)
        .maybeSingle();
  }

  Future<void> _togglePresence(bool currentlyPresent) async {
    if (_presenceBusy) return;
    setState(() { _presenceBusy = true; _presenceMessage = null; });
    try {
      final action = widget.presenceAction;
      if (action != null) {
        await action(currentlyPresent).timeout(_requestTimeout);
      } else {
        await Supabase.instance.client.rpc(currentlyPresent ? 'pt_check_out' : 'pt_check_in').timeout(_requestTimeout);
      }
      if (mounted) {
        // The server just confirmed the action; use its result instead of blocking
        // the button behind a second network request.
        final result = currentlyPresent ? null : <String, dynamic>{};
        setState(() {
          _presence = Future.value(result);
          _presenceMessage = currentlyPresent ? 'Salondan ayrılışın kaydedildi.' : 'Salon durumun yöneticiye bildirildi.';
        });
      }
    } catch (_) {
      if (mounted) setState(() {
        _presenceMessage = 'Salon durumu kaydedilemedi. Lütfen tekrar dene.';
        _presence = _presenceRequest();
      });
    } finally {
      if (mounted) setState(() => _presenceBusy = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadAssignableMembers() async {
    final client = Supabase.instance.client;
    final now = DateTime.now().toUtc().toIso8601String();
    final memberships = await client.from('memberships')
        .select('member_id')
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now);
    final ids = memberships.map((row) => row['member_id'] as String).toSet().toList();
    if (ids.isEmpty) return [];
    final profiles = await client.from('profiles')
        .select('id,full_name,phone')
        .eq('role', 'member')
        .inFilter('id', ids)
        .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  Future<void> _assignOwnMember() async {
    if (_assignmentBusy) return;
    setState(() => _assignmentBusy = true);
    late final List<Map<String, dynamic>> members;
    try {
      members = await _loadAssignableMembers().timeout(_requestTimeout);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aktif üyeler yüklenemedi. Tekrar deneyin.')),
      );
      return;
    } finally {
      if (mounted) setState(() => _assignmentBusy = false);
    }
    if (!mounted) return;
    if (members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Atanabilecek aktif üyelik bulunamadı.')));
      return;
    }
    String? memberId = members.first['id'] as String;
    final start = DateTime.now();
    DateTime end = start.add(const Duration(days: 30));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('Kendine danışan ata'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: memberId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Aktif üye'),
              items: members.map((member) => DropdownMenuItem(
                value: member['id'] as String,
                child: Text(member['full_name']?.toString() ?? 'Üye', overflow: TextOverflow.ellipsis),
              )).toList(),
              onChanged: (value) => setDialog(() => memberId = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Atama bitiş tarihi'),
              subtitle: Text('${end.day}.${end.month}.${end.year}'),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: dialogContext,
                  initialDate: end,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (picked != null) setDialog(() => end = picked);
              },
            ),
            const Text('Atama yönetici ekranında da görünecek.', style: TextStyle(fontSize: 12, color: AppTheme.muted)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Danışanı ata')),
          ],
        ),
      ),
    );
    if (!mounted || ok != true || memberId == null) return;
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('pt_assignments').upsert({
        'staff_id': userId,
        'member_id': memberId,
        'staff_role': 'pt',
        'active': true,
        'starts_on': DateTime.now().toIso8601String().substring(0, 10),
        'ends_on': end.toIso8601String().substring(0, 10),
      }, onConflict: 'staff_id,member_id,staff_role');
      if (mounted) {
        setState(() { _students = _studentsRequest(); _programs = _programsRequest(); });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Danışan atandı. Yönetici de bu atamayı görebilir.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Danışan atanamadı: $error')),
      );
    }
  }

  Future<List<Map<String, dynamic>>> _loadPrograms() async {
    if (!_isPt) return [];
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return [];
    final rows = await client.from('workout_programs')
        .select('id,name,member_id,starts_on,created_at')
        .eq('pt_id', userId)
        .eq('active', true)
        .order('starts_on', ascending: true);
    final programs = List<Map<String, dynamic>>.from(rows);
    if (programs.isEmpty) return [];
    final ids = programs.map((p) => p['member_id'] as String).toSet().toList();
    final profiles = await client.from('profiles')
        .select('id,full_name')
        .inFilter('id', ids);
    final names = {for (final p in profiles) p['id'] as String: p['full_name']};
    return programs.map((p) => {...p, 'member_name': names[p['member_id']] ?? 'Danışan'}).toList();
  }

  Future<List<Map<String, dynamic>>> _loadStudents() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return [];
    // Fetch active assignments first, then apply date validity locally.
    // This avoids PostgREST OR-filter parsing differences for nullable ends_on.
    // Assignment dates are gym-local calendar dates; do not shift them to UTC.
    final localNow = DateTime.now();
    final today = '${localNow.year.toString().padLeft(4, '0')}-${localNow.month.toString().padLeft(2, '0')}-${localNow.day.toString().padLeft(2, '0')}';
    final assignments = await client.from('pt_assignments')
        .select('member_id,starts_on,ends_on')
        .eq('staff_id', userId)
        .eq('staff_role', widget.role)
        .eq('active', true);
    final ids = assignments
        .where((row) {
          final startsOn = row['starts_on']?.toString();
          final endsOn = row['ends_on']?.toString();
          return startsOn != null &&
              startsOn.compareTo(today) <= 0 &&
              (endsOn == null || endsOn.compareTo(today) >= 0);
        })
        .map((row) => row['member_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    if (ids.isEmpty) return [];
    final profiles = await client.from('profiles')
        .select('id,full_name,phone')
        .inFilter('id', ids)
        .eq('role', 'member')
        .order('full_name');
    return List<Map<String, dynamic>>.from(profiles);
  }

  Widget _dashboardMetric(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white12),
    ),
    child: Row(children: [
      Icon(icon, color: AppTheme.lime, size: 19),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
      ])),
    ]),
  );

  Widget _shortcut(String title, String detail, IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(17),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 23),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(detail, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children: [const Icon(Icons.bolt, color: AppTheme.lime), const SizedBox(width: 8), Expanded(child: Text(_isPt ? 'H2H ANTRENÖR' : 'H2H DİYETİSYEN', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5)))]),
      actions: [
        if (_isPt) IconButton(
          tooltip: 'Üye mesajları',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtMessagingScreen())),
          icon: const Icon(Icons.chat_bubble_outline),
        ),
        IconButton(
        tooltip: 'Çıkış yap',
        onPressed: () => Supabase.instance.client.auth.signOut(),
        icon: const Icon(Icons.logout),
      )],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _students,
      builder: (context, snapshot) {
        final studentsReady = snapshot.connectionState == ConnectionState.done && !snapshot.hasError;
        final students = studentsReady ? snapshot.data ?? <Map<String, dynamic>>[] : <Map<String, dynamic>>[];
        final isLoading = snapshot.connectionState != ConnectionState.done;
        return RefreshIndicator(
          onRefresh: _refreshPanel,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
            children: [
          GymEditorialBanner(title: _isPt ? 'Antrenör paneli' : 'Diyetisyen paneli', subtitle: 'Danışanlar ve çalışma takvimi'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF292929), AppTheme.navy],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.lime.withValues(alpha: .22)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: _dashboardMetric('Aktif danışan', studentsReady ? '${students.length}' : '—', Icons.people_alt_outlined)),
                const SizedBox(width: 10),
                Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _programs,
                  builder: (context, state) => _dashboardMetric(
                    _isPt ? 'Aktif program' : 'Danışan',
                    _isPt ? (state.connectionState == ConnectionState.done && !state.hasError ? '${state.data?.length ?? 0}' : '—') : (studentsReady ? '${students.length}' : '—'),
                    Icons.event_note_outlined,
                  ),
                )),
              ]),
            ]),
          ),
          if (_isPt) ...[
            const SizedBox(height: 14),
            FutureBuilder<Map<String, dynamic>?>(
              future: _presence,
              builder: (context, presence) {
                final waiting = presence.connectionState != ConnectionState.done;
                final failed = presence.hasError;
                final isPresent = !waiting && !failed && presence.data != null;
                final checkedIn = DateTime.tryParse(presence.data?['checked_in_at']?.toString() ?? '')?.toLocal();
                final timeLabel = checkedIn == null ? '' : ' • ${checkedIn.hour.toString().padLeft(2, '0')}:${checkedIn.minute.toString().padLeft(2, '0')}';
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: AppTheme.panelRaised, borderRadius: BorderRadius.circular(14)),
                          child: Icon(isPresent ? Icons.check_circle_outline : Icons.location_on_outlined, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(waiting ? 'Salon durumu' : failed ? 'Durum doğrulanamadı' : isPresent ? 'Salondasın$timeLabel' : 'Salon dışındasın',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(waiting ? 'Durum kontrol ediliyor…' : failed ? 'Bağlantıyı kontrol edip yeniden dene.' : 'Durumun yöneticiye iletilir.',
                            style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                        ])),
                      ]),
                      const SizedBox(height: 16),
                      if (waiting) const LinearProgressIndicator()
                      else FilledButton.icon(
                        key: const ValueKey('pt-presence-action'),
                        onPressed: _presenceBusy ? null : failed
                          ? () => setState(() { _presence = _presenceRequest(); _presenceMessage = null; })
                          : () => _togglePresence(isPresent),
                        icon: Icon(failed ? Icons.refresh : isPresent ? Icons.logout : Icons.login),
                        label: Text(_presenceBusy ? 'Kaydediliyor…' : failed ? 'Tekrar dene' : isPresent ? 'Salondan Ayrıldım' : 'Buradayım'),
                      ),
                      if (_presenceMessage != null && !waiting) ...[
                        const SizedBox(height: 9),
                        Text(_presenceMessage!, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                      ],
                    ]),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
              onPressed: _assignmentBusy ? null : _assignOwnMember,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Kendime danışan ata'),
            )),
          ],
          const SizedBox(height: 20),
          const PremiumSectionTitle('Hızlı erişim'),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, constraints) => Wrap(spacing: 10, runSpacing: 10, children: [
            if (_isPt) SizedBox(width: constraints.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 19 ? constraints.maxWidth : (constraints.maxWidth - 10) / 2, child: _shortcut('Takvimim', 'Seans ve randevular', Icons.calendar_month_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtAppointmentsScreen())))),
            if (_isPt) SizedBox(width: constraints.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 19 ? constraints.maxWidth : (constraints.maxWidth - 10) / 2, child: _shortcut('Mesajlar', 'Danışanlarınla iletişim', Icons.chat_bubble_outline,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PtMessagingScreen())))),
            SizedBox(width: constraints.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 19 ? constraints.maxWidth : (constraints.maxWidth - 10) / 2, child: _shortcut('Müsaitlik', 'Çalışma saatlerini düzenle', Icons.schedule_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAvailabilityManageScreen())))),
            SizedBox(width: constraints.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 19 ? constraints.maxWidth : (constraints.maxWidth - 10) / 2, child: _shortcut('Etkinlikler', 'Salon etkinlikleri ve katılım', Icons.event_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommunityHubScreen())))),
            SizedBox(width: constraints.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 19 ? constraints.maxWidth : (constraints.maxWidth - 10) / 2, child: _shortcut('Bildirimler', 'Yeni duyuruları görüntüle', Icons.notifications_outlined,
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen())))),
          ])),
          const SizedBox(height: 18),

          Row(children: [
            Expanded(child: Text('Danışanlar', style: Theme.of(context).textTheme.titleLarge)),
            IconButton(tooltip: 'Paneli yenile', onPressed: _refreshPanel, icon: const Icon(Icons.refresh)),
          ]),
          if (!studentsReady) Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(isLoading ? 'Danışanlar yükleniyor…' : 'Danışanlar yüklenemedi.'),
              const SizedBox(height: 12),
              if (isLoading) const LinearProgressIndicator()
              else OutlinedButton.icon(onPressed: _refreshPanel, icon: const Icon(Icons.refresh), label: const Text('Yeniden yükle')),
            ]),
          )),
          if (studentsReady && students.isEmpty) Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.person_add_alt_1, color: AppTheme.lime, size: 24),
                  SizedBox(width: 9),
                  Expanded(child: Text('Danışan listen henüz boş',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                ]),
                const SizedBox(height: 8),
                const Text('Aktif üyeler arasından danışan atadığında kişisel programları, gelişim kayıtları ve antrenman geçmişleri bu panelde görünecek.',
                  style: TextStyle(color: AppTheme.muted, height: 1.45)),
                if (_isPt) ...[
                  const SizedBox(height: 13),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: _assignmentBusy ? null : _assignOwnMember,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('İlk danışanını ata'),
                  )),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 18),
          if (_isPt) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Aktif antrenman programların', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _programs,
                    builder: (context, programs) {
                      if (programs.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                      if (programs.hasError) return OutlinedButton.icon(onPressed: () => setState(() { _programs = _programsRequest(); }), icon: const Icon(Icons.refresh), label: const Text('Programları yeniden yükle'));
                      final rows = programs.data ?? [];
                      if (programs.hasError) return const ListTile(title: Text('Program listesi yüklenemedi.'));
                      if (rows.isEmpty) return const Text('Henüz aktif program yok. Danışan listesinden yeni program oluşturabilirsin.');
                      return Column(children: rows.map((p) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_note, color: AppTheme.lime),
                        title: Text(p['name']?.toString() ?? 'Antrenman programı'),
                        subtitle: Text('${p['member_name']} • Başlangıç: ${p['starts_on'] ?? '—'}'),
                      )).toList());
                    },
                  ),
                ]),
              ),
            ),
            Card(child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Birebir antrenman programı', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                const Text('Her danışan için ayrı günler ve egzersizler belirle. Program yalnızca seçtiğin üyeye atanır. Hazır program paylaşımı yoktur.'),
                const SizedBox(height: 12),
                ...students.map((student) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person, color: AppTheme.lime)),
                  title: Text(student['full_name'] as String? ?? 'Danışan'),
                  subtitle: const Text('Kişiye özel program oluştur'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => PtProgramEditorScreen(
                        memberId: student['id'] as String,
                        memberName: student['full_name'] as String? ?? 'Danışan',
                      ),
                    ));
                    if (changed == true && mounted) {
                      setState(() { _students = _studentsRequest(); _programs = _programsRequest(); });
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program danışana atandı.')));
                    }
                  },
                )),
              ]),
            )),
            const Divider(height: 28),
          ],
          ...students.map((student) => Card(
            child: ExpansionTile(
              leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person, color: AppTheme.lime)),
              title: Text(student['full_name'] as String? ?? 'Üye'),
              subtitle: Text(student['phone'] as String? ?? 'Telefon bilgisi yok'),
              onExpansionChanged: (expanded) => setState(() {
                final id = student['id'].toString();
                if (expanded) { _expandedStudents.add(id); } else { _expandedStudents.remove(id); }
              }),
              children: [
                if (_expandedStudents.contains(student['id'].toString())) ...[
                ListTile(
                  leading: const Icon(Icons.calendar_view_week),
                  title: const Text('Haftalık program ata'),
                  subtitle: const Text('Pazartesi–Pazar randevu planı'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => WeeklyServicePlanScreen(
                      memberId: student['id'] as String,
                      memberName: student['full_name'] as String? ?? 'Üye',
                      canEdit: true,
                    ),
                  )),
                ),
                if (!_isPt) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => DietitianPlanHistoryScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Danışan',
                          ),
                        )),
                        icon: const Icon(Icons.history),
                        label: const Text('Beslenme planı geçmişi'),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => DietitianPlanEditorScreen(
                            memberId: student['id'] as String,
                            memberName: student['full_name'] as String? ?? 'Danışan',
                          ),
                        )),
                        icon: const Icon(Icons.restaurant_menu),
                        label: const Text('Kişiye özel beslenme planı oluştur'),
                      ),
                    ),
                  ),
                ] else
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: Supabase.instance.client.from('workout_programs')
                      .select('id,name,active,created_at')
                      .eq('member_id', student['id'])
                      .order('created_at', ascending: false),
                    builder: (context, programs) {
                      if (programs.connectionState != ConnectionState.done) return const Padding(
                        padding: EdgeInsets.all(16), child: CircularProgressIndicator());
                      final rows = programs.data ?? [];
                      if (rows.isEmpty) return const ListTile(title: Text('Henüz program oluşturulmamış.'));
                      return Column(children: rows.map((p) => ListTile(
                        leading: const Icon(Icons.fitness_center),
                        title: Text(p['name'] as String),
                        subtitle: Text((p['active'] == true) ? 'Aktif program' : 'Pasif program'),
                      )).toList());
                    },
                  ),
                if (_isPt) Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PtMemberProgressScreen(
                          memberId: student['id'] as String,
                          memberName: student['full_name'] as String? ?? 'Üye',
                        ),
                      )),
                      icon: const Icon(Icons.insights),
                      label: const Text('Gelişim ve ölçüm takibi'),
                    ),
                  ),
                ),
                if (_isPt) FutureBuilder<List<Map<String, dynamic>>>(
                  future: Supabase.instance.client.from('workout_logs')
                    .select('performed_at,set_number,reps,weight,exercises(name)')
                    .eq('member_id', student['id'])
                    .order('performed_at', ascending: false)
                    .limit(15)
                    .then((rows) => List<Map<String, dynamic>>.from(rows)),
                  builder: (context, logs) {
                    if (logs.connectionState != ConnectionState.done) return const Padding(
                      padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                    if (logs.hasError) return const ListTile(title: Text('Antrenman geçmişi yüklenemedi.'));
                    final entries = logs.data ?? [];
                    if (entries.isEmpty) return const ListTile(title: Text('Henüz antrenman kaydı yok.'));
                    return Column(children: [
                      const ListTile(leading: Icon(Icons.insights), title: Text('Son antrenman kayıtları')),
                      ...entries.map((entry) {
                        final exercise = entry['exercises'] as Map? ?? {};
                        final date = DateTime.tryParse(entry['performed_at'] as String? ?? '')?.toLocal();
                        final stamp = date == null ? '' : '${date.day}.${date.month} • ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                        return ListTile(
                          dense: true,
                          title: Text(exercise['name'] as String? ?? 'Egzersiz'),
                          subtitle: Text('${entry['reps']} tekrar • ${entry['weight']} kg • Set ${entry['set_number']}'),
                          trailing: Text(stamp),
                        );
                      }),
                    ]);
                  },
                ),
                if (!_isPt) FutureBuilder<List<Map<String, dynamic>>>(
                  future: Supabase.instance.client.from('water_logs')
                    .select('amount_ml,logged_at')
                    .eq('member_id', student['id'])
                    .order('logged_at', ascending: false)
                    .limit(12)
                    .then((rows) => List<Map<String, dynamic>>.from(rows)),
                  builder: (context, water) {
                    if (water.connectionState != ConnectionState.done) return const Padding(
                      padding: EdgeInsets.all(12), child: LinearProgressIndicator());
                    final entries = water.data ?? [];
                    final total = entries.fold<int>(0, (sum, row) => sum + (row['amount_ml'] as int? ?? 0));
                    return ListTile(
                      leading: const Icon(Icons.water_drop),
                      title: Text('Son 12 kayıtta ${total} ml su'),
                      subtitle: Text('${entries.length} su kaydı görüntülendi'),
                    );
                  },
                ),
                ],
              ],
            ),
          )),
        ]));
      },
    ),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Panel'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Takvim'),
        NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications), label: 'Bildirimler'),
      ],
      onSelected: (index) {
        final page = index == 1
          ? (_isPt ? const PtAppointmentsScreen() : const StaffAvailabilityManageScreen())
          : index == 2 ? const NotificationInboxScreen() : null;
        if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
    ),
  );
}
```

## `mobile/lib/features/owner/owner_dashboard_screen.dart`
Owner workspace and its navigation.

```dart
import 'package:flutter/material.dart';
import '../../core/widgets/settled_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../core/widgets/role_navigation_bar.dart';
import 'owner_membership_screen.dart';
import '../staff/weekly_service_plan_screen.dart';
import '../staff/pt_program_editor_screen.dart';
import 'owner_staff_management_screen.dart';
import 'owner_operations_screen.dart';
import '../member/member_notifications_screen.dart';
import 'owner_ai_assistant_screen.dart';
import '../community/community_hub_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});
  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List<Map<String, dynamic>>> _members;
  late Future<int?> _occupancy;

  @override
  void initState() {
    super.initState();
    _members = _loadMembers().timeout(const Duration(seconds: 15));
    _occupancy = _loadOccupancy().timeout(const Duration(seconds: 15));
  }

  Future<List<Map<String, dynamic>>> _loadMembers() async {
    final client = Supabase.instance.client;
    final profiles = await client.from('profiles')
      .select('id,full_name,phone,role')
      .eq('role', 'member')
      .order('full_name');
    final profileRows = List<Map<String, dynamic>>.from(profiles);
    if (profileRows.isEmpty) return [];
    final ids = profileRows.map((row) => row['id'] as String).toList();
    final membershipRows = await client.from('memberships')
      .select('id,member_id,starts_at,ends_at,status')
      .inFilter('member_id', ids)
      .order('starts_at', ascending: false);
    final latestByMember = <String, Map<String, dynamic>>{};
    for (final row in membershipRows) {
      final memberId = row['member_id'] as String;
      latestByMember.putIfAbsent(memberId, () => Map<String, dynamic>.from(row));
    }
    return profileRows.map((profile) => {
      ...profile,
      'membership': latestByMember[profile['id']],
    }).toList();
  }

  Future<int?> _loadOccupancy() async {
    final value = await Supabase.instance.client.rpc('get_gym_occupancy');
    return value as int?;
  }

  void _refresh() => setState(() { _members = _loadMembers().timeout(const Duration(seconds: 15)); _occupancy = _loadOccupancy().timeout(const Duration(seconds: 15)); });


  Future<void> _showMemberActions(Map<String, dynamic> member) async {
    final membership = member['membership'] as Map<String, dynamic>?;
    final name = member['full_name'] as String? ?? 'Üye';
    final status = membership == null
        ? 'Üyelik kaydı yok'
        : (membership['status'] == 'active' ? 'Aktif üyelik' : 'Aktif olmayan üyelik');
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${member['phone'] ?? 'Telefon bilgisi yok'} • $status',
                  style: Theme.of(sheetContext).textTheme.bodySmall),
              if (membership != null) ...[
                const SizedBox(height: 8),
                Text('Başlangıç: ${_dateLabel(membership['starts_at'])}'),
                Text('Bitiş: ${_dateLabel(membership['ends_at'])}'),
              ],
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.card_membership),
                title: const Text('Üyelik işlemlerini aç'),
                subtitle: const Text('Paket tanımla ve üyelik geçmişini yönet'),
                onTap: () => Navigator.pop(sheetContext, 'membership'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.assignment_outlined),
                title: const Text('Antrenman programı ata'),
                subtitle: const Text('Haftanın günlerine göre program düzenle'),
                onTap: () => Navigator.pop(sheetContext, 'workout'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_view_week),
                title: const Text('Haftalık program ata'),
                subtitle: const Text('Pazartesi–Pazar randevu planı'),
                onTap: () => Navigator.pop(sheetContext, 'weekly'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.pause_circle_outline),
                title: const Text('Dondurma talebi oluştur'),
                subtitle: const Text('Bu üye adına incelemeye gönder'),
                onTap: () => Navigator.pop(sheetContext, 'freeze'),
              ),
              if (membership != null && membership['status'] == 'active')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.block, color: AppTheme.danger),
                  title: const Text('Üyeliği sonlandır', style: TextStyle(color: AppTheme.danger)),
                  subtitle: const Text('İşlem onayından sonra üyelik kapatılır'),
                  onTap: () => Navigator.pop(sheetContext, 'end'),
                ),
            ],
          ),
        )),
      ),
    );

    if (!mounted) return;
    if (action == 'membership') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OwnerMembershipScreen()));
      if (mounted) _refresh();
    } else if (action == 'workout') {
      final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PtProgramEditorScreen(
        memberId: member['id'] as String, memberName: name,
      )));
      if (mounted && changed == true) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program danışana atandı.')));
      }
    } else if (action == 'weekly') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => WeeklyServicePlanScreen(
        memberId: member['id'] as String, memberName: name, canEdit: true,
      )));
    } else if (action == 'freeze') {
      await _createFreezeRequest(member);
    } else if (action == 'end' && membership != null) {
      final confirmed = await showSettledDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Üyeliği sonlandır?'),
          content: Text('$name adlı üyenin aktif üyeliği sonlandırılacak. Bu işlem geri alınamaz.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sonlandır'),
            ),
          ],
        ),
      );
      if (confirmed == true) await _endMembership(membership['id'] as String);
    }
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Future<void> _endMembership(String id) async {
    try {
      await Supabase.instance.client.rpc('owner_end_membership', params: {'target_membership': id});
      if (mounted) {
        _refresh();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Üyelik sonlandırıldı.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Üyelik sonlandırılamadı: $error')),
      );
    }
  }

  Future<void> _createFreezeRequest(Map<String, dynamic> member) async {
    DateTime start = DateTime.now().add(const Duration(days: 1));
    DateTime end = start.add(const Duration(days: 6));
    final reason = TextEditingController();
    final ok = await showSettledDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text('${member['full_name'] ?? 'Üye'} için dondurma talebi'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Başlangıç tarihi'),
              subtitle: Text(_dateLabel(start)),
              onTap: () async {
                final date = await showDatePicker(
                  context: dialogContext,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDate: start,
                );
                if (date != null) setDialog(() { start = date; if (end.isBefore(start)) end = start; });
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bitiş tarihi'),
              subtitle: Text(_dateLabel(end)),
              onTap: () async {
                final date = await showDatePicker(
                  context: dialogContext,
                  firstDate: start,
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                  initialDate: end.isBefore(start) ? start : end,
                );
                if (date != null) setDialog(() => end = date);
              },
            ),
            TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Talep oluştur')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await Supabase.instance.client.rpc('owner_create_freeze_request', params: {
          'p_target_member': member['id'],
          'p_starts_on': start.toIso8601String().substring(0, 10),
          'p_ends_on': end.toIso8601String().substring(0, 10),
          'p_request_reason': reason.text.trim(),
        });
        if (mounted) {
          _refresh();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dondurma talebi oluşturuldu. İşlemler bölümünden onaylayabilirsin.')));
        }
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dondurma talebi oluşturulamadı: $error')),
        );
      }
    }
    reason.dispose();
  }

  Widget _overviewStat(String label, String value, IconData icon) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.lime, size: 19),
        const SizedBox(height: 8),
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
    ),
  );

  Widget _quickAction(BuildContext context, IconData icon, String title, String subtitle, Widget page) => Card(
    child: ListTile(
      leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .12), child: Icon(icon, color: AppTheme.lime)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Expanded(child: Text('H2H YÖNETİM', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .8)))]),
      actions: [
        IconButton(tooltip: 'Bildirimler', icon: const Icon(Icons.notifications_outlined), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationInboxScreen()))),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
        IconButton(onPressed: () => Supabase.instance.client.auth.signOut(),
          icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _members,
      builder: (context, snapshot) {
        final membersReady = snapshot.connectionState == ConnectionState.done && !snapshot.hasError;
        final members = membersReady ? snapshot.data ?? <Map<String, dynamic>>[] : <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [

            const GymEditorialBanner(title: 'Salon yönetimi', subtitle: 'Üyelikler ve salon operasyonları'),
            const SizedBox(height: 18),
            FutureBuilder<int?>(
              future: _occupancy,
              builder: (context, occupancy) => Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_2, color: AppTheme.white, size: 30),
                  title: const Text('Anlık salon doluluğu'),
                  subtitle: Text(occupancy.hasError ? 'Doluluğa şu an ulaşılamıyor.' : occupancy.data == null ? 'Salon kapasitesi tanımlanmamış.' : 'Kapasitenin ${occupancy.data}%’i dolu'),
                  trailing: occupancy.connectionState == ConnectionState.waiting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(occupancy.data == null ? '—' : '${occupancy.data}%', style: Theme.of(context).textTheme.headlineSmall),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.accentSoft,
                  child: Icon(Icons.auto_awesome, color: AppTheme.lime),
                ),
                title: const Text('Yönetim AI asistanı'),
                subtitle: const Text('Dersler, katılım, vardiyalar ve salon doluluğu'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OwnerAiAssistantScreen()),
                ),
              ),
            ),
            const SizedBox(height: 22),
            const PremiumSectionTitle('Üyelik özeti'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _overviewStat('Toplam üye', membersReady ? '${members.length}' : '—', Icons.groups_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _overviewStat('Aktif üyelik', membersReady ? '${members.where((m) {
                final membership = m['membership'] as Map<String, dynamic>?;
                if (membership == null || membership['status'] != 'active') return false;
                final start = DateTime.tryParse(membership['starts_at']?.toString() ?? '');
                final end = DateTime.tryParse(membership['ends_at']?.toString() ?? '');
                final now = DateTime.now();
                return (start == null || !start.isAfter(now)) && (end == null || end.isAfter(now));
              }).length}' : '—', Icons.verified_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _overviewStat('İşlem bekleyen', membersReady ? '${members.where((m) => m['membership'] == null || (m['membership'] as Map<String, dynamic>)['status'] != 'active').length}' : '—', Icons.pending_actions_outlined)),
            ]),
            const SizedBox(height: 20),
            Text('Yönetim kısayolları', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            _quickAction(context, Icons.people_alt_outlined, 'Üyelik ve paketler', 'Üye listesi, paket ve üyelik işlemleri', const OwnerMembershipScreen()),
            _quickAction(context, Icons.badge_outlined, 'Personel ve PT takibi', 'Salon durumu, danışan atamaları ve personel', const OwnerStaffManagementScreen()),
            _quickAction(context, Icons.event_outlined, 'Salon etkinlikleri', 'Etkinlik oluşturma ve katılım yönetimi', const CommunityHubScreen()),
            _quickAction(context, Icons.tune, 'Salon işlemleri', 'Yoklama, talepler ve operasyon raporları', const OwnerOperationsScreen()),

            const SizedBox(height: 10),
            if (!membersReady) Card(child: ListTile(
              title: Text(snapshot.hasError ? 'Üye listesi yüklenemedi.' : 'Üye listesi yükleniyor…'),
              trailing: snapshot.hasError ? IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)) : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )),
            if (membersReady) Card(
              child: ExpansionTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Üye listesini görüntüle'),
                subtitle: Text('${members.length} kayıtlı üye'),
                children: members.map((member) {
                  final membership = member['membership'] as Map<String, dynamic>?;
                  final start = membership == null ? null : DateTime.tryParse(membership['starts_at'] as String);
                  final end = membership == null ? null : DateTime.tryParse(membership['ends_at'] as String);
                  final now = DateTime.now();
                  final remaining = end?.difference(now).inDays;
                  final status = membership == null ? 'Üyelik yok' :
                    (membership['status'] != 'active' ? 'Pasif' :
                      (start != null && start.isAfter(now) ? 'Başlangıç bekliyor' :
                        (end == null || end.isBefore(now) ? 'Süresi dolmuş' : '$remaining gün kaldı')));
                  return ListTile(
                    leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .14), child: const Icon(Icons.person, color: AppTheme.lime)),
                    title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                    subtitle: Text('${member['phone'] ?? 'Telefon yok'} • $status'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showMemberActions(member),
                  );
                }).toList(),
              ),
            ),
          ],
        );
      },
    ),
    bottomNavigationBar: RoleNavigationBar(
      currentIndex: 0,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Genel'),
        NavigationDestination(icon: Icon(Icons.card_membership), selectedIcon: Icon(Icons.card_membership), label: 'Üyelikler'),
        NavigationDestination(icon: Icon(Icons.tune), selectedIcon: Icon(Icons.tune), label: 'İşlemler'),
        NavigationDestination(icon: Icon(Icons.groups), selectedIcon: Icon(Icons.groups), label: 'Personel'),
      ],
      onSelected: (index) {
        final page = index == 1 ? const OwnerMembershipScreen()
          : index == 2 ? const OwnerOperationsScreen()
          : index == 3 ? const OwnerStaffManagementScreen()
          : null;
        if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
    ),
  );
}
```

## `mobile/lib/features/reception/reception_dashboard_screen.dart`
Reception workspace and navigation.

```dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/role_navigation_bar.dart';
import '../staff/group_attendance_screen.dart';
import '../owner/operations_reports_screen.dart';

class ReceptionDashboardScreen extends StatefulWidget {
  const ReceptionDashboardScreen({super.key});
  @override
  State<ReceptionDashboardScreen> createState() => _ReceptionDashboardScreenState();
}

class _ReceptionDashboardScreenState extends State<ReceptionDashboardScreen> {
  final _client = Supabase.instance.client;
  final _search = TextEditingController();
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _members = [];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _client.from('profiles')
          .select('id,full_name,phone')
          .eq('role', 'member')
          .order('full_name')
          .limit(500);
      if (mounted) setState(() => _members = List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      if (mounted) setState(() => _error = 'Üye listesi yüklenemedi. Resepsiyon erişim izinlerini kontrol edin.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _members;
    return _members.where((m) =>
      (m['full_name'] as String? ?? '').toLowerCase().contains(q) ||
      (m['phone'] as String? ?? '').toLowerCase().contains(q)
    ).toList();
  }

  Future<Map<String, dynamic>> _membership(String memberId) async {
    final rows = await _client.from('memberships')
        .select('id,status,starts_at,ends_at,membership_packages(name)')
        .eq('member_id', memberId)
        .order('ends_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> _openCheckin(String memberId) async {
    final rows = await _client.from('checkins')
        .select('id,checked_in_at')
        .eq('member_id', memberId)
        .isFilter('checked_out_at', null)
        .order('checked_in_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  Future<Map<String, dynamic>?> _activeFreeze(String memberId) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await _client.from('freeze_requests')
        .select('starts_on,ends_on')
        .eq('member_id', memberId)
        .eq('status', 'approved')
        .lte('starts_on', today)
        .gte('ends_on', today)
        .limit(1);
    return rows.isEmpty ? null : Map<String, dynamic>.from(rows.first);
  }

  bool _hasValidMembership(Map<String, dynamic> membership) {
    if (membership['status'] != 'active') return false;
    final start = DateTime.tryParse(membership['starts_at']?.toString() ?? '');
    final end = DateTime.tryParse(membership['ends_at']?.toString() ?? '');
    final now = DateTime.now();
    return start != null && end != null && !now.isBefore(start) && now.isBefore(end);
  }

  Future<void> _showMember(Map<String, dynamic> member) async {
    final id = member['id'] as String;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([_membership(id), _openCheckin(id), _activeFreeze(id)]);
      // Future.wait returns a nullable common type because the three queries
      // have different result nullability. Restore each query's declared type.
      final membership = results[0] as Map<String, dynamic>;
      final checkin = results[1] as Map<String, dynamic>?;
      final freeze = results[2] as Map<String, dynamic>?;
      if (!mounted) return;
      final valid = _hasValidMembership(membership);
      final frozen = freeze != null;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(member['full_name'] as String? ?? 'Üye', style: Theme.of(context).textTheme.titleLarge),
            Text(member['phone'] as String? ?? 'Telefon kayıtlı değil'),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(frozen ? Icons.pause_circle : valid ? Icons.verified : Icons.warning_amber, color: frozen ? Colors.orange : valid ? Colors.green : Colors.orange),
              title: Text(frozen ? 'Üyelik şu anda dondurulmuş' : valid ? 'Üyelik aktif' : 'Geçerli aktif üyelik bulunamadı'),
              subtitle: Text(frozen ? 'Dondurma: ${freeze['starts_on']} – ${freeze['ends_on']}' : membership.isEmpty ? 'Üyelik kaydı yok' : 'Bitiş: ${membership['ends_at']}'),
            ),
            if (checkin != null) ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.login),
              title: const Text('Şu anda salonda'),
              subtitle: Text('Giriş: ${checkin['checked_in_at']}'),
            ),
            const SizedBox(height: 8),
            if (checkin == null)
              FilledButton.icon(
                onPressed: !valid || frozen ? null : () async {
                  try {
                    await _client.rpc('reception_checkin', params: {'target_member': id});
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) _message('Giriş kaydedildi.');
                  } catch (_) { if (mounted) _message('Giriş kaydedilemedi. Tekrar kontrol edin.'); }
                },
                icon: const Icon(Icons.login), label: const Text('Giriş kaydet'),
              )
            else
              FilledButton.icon(
                onPressed: () async {
                  try {
                    await _client.rpc('reception_checkout', params: {'target_checkin': checkin['id']});
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) _message('Çıkış kaydedildi.');
                  } catch (_) { if (mounted) _message('Çıkış kaydedilemedi. Tekrar kontrol edin.'); }
                },
                icon: const Icon(Icons.logout), label: const Text('Çıkış kaydet'),
              ),
          ]),
        )),
      );
    } catch (_) {
      if (mounted) _message('Üyelik veya giriş bilgisi alınamadı.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
    _loadMembers();
  }

  @override
  Widget build(BuildContext context) {
    final members = _filtered;
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [Icon(Icons.bolt, color: AppTheme.lime), SizedBox(width: 8), Expanded(child: Text('Resepsiyon', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800)))]),
        actions: [
          
          IconButton(onPressed: _loading ? null : _loadMembers, icon: const Icon(Icons.refresh), tooltip: 'Yenile'),
          IconButton(onPressed: () => _client.auth.signOut(), icon: const Icon(Icons.logout), tooltip: 'Çıkış yap'),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 2), child: Row(children: [
          Expanded(child: Text('Üye işlemleri', style: Theme.of(context).textTheme.headlineSmall)),
          const Icon(Icons.badge_outlined, color: AppTheme.orange),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: AppTheme.lime),
              hintText: 'Üye adı veya telefonla ara',
              filled: true,
              fillColor: AppTheme.panel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppTheme.surfaceBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppTheme.lime)),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 2, 20, 12), child: Row(children: [
          const Icon(Icons.people_alt_outlined, color: AppTheme.lime, size: 19),
          const SizedBox(width: 8),
          const Expanded(child: Text('ÜYE KAYITLARI', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 11))),
          Text('${members.length} sonuç', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        ])),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!)),
        Expanded(child: members.isEmpty
          ? Center(child: Text(_loading ? 'Üyeler yükleniyor…' : 'Eşleşen üye bulunamadı.'))
          : ListView.separated(
              itemCount: members.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (context, index) {
                final member = members[index];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(17), border: Border.all(color: AppTheme.surfaceBorder)),
                  child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                  leading: CircleAvatar(backgroundColor: AppTheme.lime.withValues(alpha: .13), child: const Icon(Icons.person_outline, color: AppTheme.lime)),
                  title: Text(member['full_name'] as String? ?? 'İsimsiz üye'),
                  subtitle: Text(member['phone'] as String? ?? 'Telefon yok'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _loading ? null : () => _showMember(member),
                ));
              },
            )),
      ]),
      bottomNavigationBar: RoleNavigationBar(
        currentIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.people), selectedIcon: Icon(Icons.people), label: 'Üyeler'),
          NavigationDestination(icon: Icon(Icons.fact_check), selectedIcon: Icon(Icons.fact_check), label: 'Dersler'),
          NavigationDestination(icon: Icon(Icons.analytics), selectedIcon: Icon(Icons.analytics), label: 'Raporlar'),
        ],
        onSelected: (index) {
          final page = index == 1 ? const GroupAttendanceScreen()
            : index == 2 ? const OperationsReportsScreen()
            : null;
          if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
        },
      ),
    );
  }
}
```
