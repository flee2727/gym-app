import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/firebase_startup.dart';
import '../../core/services/push_device_service.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import '../community/community_hub_screen.dart';
import 'member_attendance_action.dart';
import 'member_calendar_screen.dart';
import 'member_dashboard_provider.dart';
import 'member_exercise_log_screen.dart';
import 'member_notifications_screen.dart';
import 'member_nutrition_screen.dart';
import 'member_pricing_screen.dart';
import 'member_profile_insights.dart';
import 'member_sport_features_screen.dart';
import 'member_strength_league_screen.dart';
import 'member_workout_screen.dart';
import 'pt_messaging_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key, this.attendance});
  final Widget? attendance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    final hasPt = ref.watch(memberPtAccessProvider).asData?.value == true;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const _Brand(),
        actions: [
          IconButton(
            tooltip: 'Bildirimler',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationInboxScreen()),
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Diğer',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              if (value == 'refresh') {
                ref.invalidate(memberDashboardProvider);
                ref.invalidate(memberPtAccessProvider);
              }
              if (value == 'logout') ref.read(authRepositoryProvider).signOut();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'refresh', child: Text('Yenile')),
              PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
            ],
          ),
        ],
      ),
      body: dashboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Bilgiler yüklenemedi. İnternet bağlantını kontrol edip yeniden dene.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(memberDashboardProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Text(
                _todayLabel(),
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Günaydın, ${_firstName(data.name)}.',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: AppTheme.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Bugünkü ritmini yakala.',
                style: TextStyle(color: AppTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              const _NotificationPermissionCard(),
              _MembershipCard(data: data),
              const SizedBox(height: 12),
              if (data.error != null) ...[
                const SizedBox(height: 12),
                _InlineError(message: data.error!),
              ],
              attendance ?? const MemberAttendanceAction(),
              const SizedBox(height: 20),
              Text('Hızlı erişim', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.fitness_center_rounded,
                      label: 'Antrenman',
                      onTap: () => _open(context, const MemberWorkoutScreen()),
                    ),
                  ),
                  if (hasPt) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.restaurant_outlined,
                      label: 'Beslenme',
                      onTap: () => _open(context, const MemberNutritionScreen()),
                    ),
                  ),
                  ],
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.calendar_month_outlined,
                      label: 'Takvim',
                      onTap: () => _open(context, const MemberCalendarScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('Diğer özellikler', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final (icon, title, screen) in [
                (Icons.groups_outlined, 'Topluluk ve PT talebi', const CommunityHubScreen()),
                (Icons.directions_run, 'Spor ve aktivite', const MemberGrowthHubScreen()),
                (Icons.fitness_center_outlined, 'Egzersiz kaydı', const MemberExerciseLogScreen()),
                (Icons.history, 'Antrenman geçmişi', Scaffold(
                  appBar: AppBar(title: const Text('Antrenman geçmişi')),
                  body: const MemberWorkoutHistoryTab(),
                )),
                (Icons.emoji_events_outlined, 'Kuvvet ligi', const MemberStrengthLeagueScreen()),
                (Icons.sell_outlined, 'Salon fiyatları', const MemberPricingScreen()),
                if (hasPt) ...[
                  (Icons.chat_bubble_outline, 'PT mesajları', const PtMessagingScreen()),
                ],
              ])
                Card(
                  child: ListTile(
                    leading: Icon(icon, color: AppTheme.lime),
                    title: Text(title),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, screen),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  String _firstName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Üye';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String _todayLabel() {
    const days = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
    const months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
    final now = DateTime.now();
    return '${days[now.weekday - 1].toUpperCase()} · ${now.day} ${months[now.month - 1].toUpperCase()}';
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppTheme.lime,
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: AppTheme.lime.withValues(alpha: 0.18),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const Text(
          'H2H',
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            color: AppTheme.navy,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
      ),
      const SizedBox(width: 10),
      const Expanded(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'H2H FITNESS',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          Text(
            'ÜYE ALANI',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 7,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
            ),
          ),
        ],
      )),
    ],
  );
}

class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.data});
  final dynamic data;

  @override
  Widget build(BuildContext context) {
    final days = data.remainingDays as int?;
    final active = days != null && days > 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E2D25), Color(0xFF121B29), Color(0xFF0F1723)],
        ),
        border: Border.all(color: AppTheme.lime.withValues(alpha: 0.30)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.lime.withValues(alpha: 0.06),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'KALAN ÜYELİK',
                  style: TextStyle(
                    color: AppTheme.lime,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? AppTheme.lime : AppTheme.panelRaised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: active ? AppTheme.lime : AppTheme.line),
                ),
                child: Text(
                  active ? 'AKTİF' : 'PASİF',
                  style: TextStyle(
                    color: active ? AppTheme.navy : AppTheme.muted,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                days == null ? '—' : '$days',
                style: const TextStyle(
                  fontFamily: AppTheme.displayFont,
                  color: AppTheme.lime,
                  fontSize: 54,
                  height: 0.8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -3,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  days == null ? 'üyelik bulunamadı' : 'gün kaldı',
                  style: const TextStyle(color: AppTheme.ink, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: days == null ? 0.0 : (days / 30).clamp(0.0, 1.0),
              backgroundColor: const Color(0x1AFFFFFF),
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.lime),
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 12, runSpacing: 4,
            children: [
              const Text(
                'Üyeliğini aktif tut',
                style: TextStyle(color: AppTheme.muted, fontSize: 9.5),
              ),
              Text(
                active ? 'Devam ediyor' : 'Yenileme gerekli',
                style: TextStyle(
                  color: active ? AppTheme.lime : const Color(0xFFFFB84D),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Ink(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.lime, size: 22),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.error.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.25)),
    ),
    child: Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 11)),
  );
}

class _NotificationPermissionCard extends StatefulWidget {
  const _NotificationPermissionCard();

  @override
  State<_NotificationPermissionCard> createState() =>
      _NotificationPermissionCardState();
}

class _NotificationPermissionCardState
    extends State<_NotificationPermissionCard> {
  bool _visible = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (!FirebaseStartup.isReady) return;
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (mounted) {
        setState(() => _visible =
            settings.authorizationStatus == AuthorizationStatus.notDetermined);
      }
    } catch (_) {
      // The in-app inbox remains available without push permission.
    }
  }

  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      await FirebaseStartup.requestNotificationPermission();
      await PushDeviceService.instance.sync();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bildirim izni alınamadı. Daha sonra bildirim ayarlarından tekrar deneyebilirsin.'),
        ));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _visible = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.notifications_active_outlined, color: AppTheme.lime),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bildirimleri aç',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text(
                    'Ders ve randevu hatırlatmaları, üyelik süresi ve salon duyuruları için bildirim izni isteyebilirsin. İzin isteğe bağlıdır.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 11.5, height: 1.35),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _enable,
              child: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('İzin ver'),
            ),
          ],
        ),
      ),
    );
  }
}
