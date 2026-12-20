import 'member_attendance_action.dart';
import 'member_profile_insights.dart';
import '../community/community_hub_screen.dart';
import 'member_sport_features_screen.dart';
import 'pt_messaging_screen.dart';
import 'member_exercise_log_screen.dart';
import '../staff/weekly_service_plan_screen.dart';
import 'member_pricing_screen.dart';
import 'member_strength_league_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_calendar_screen.dart';
import 'member_dashboard_provider.dart';
import 'member_nutrition_screen.dart';
import 'member_notifications_screen.dart';
import 'member_workout_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const _Brand(),
        actions: [
            PopupMenuButton<Widget>(
              tooltip: 'Diğer özellikler',
              onSelected: (screen) => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(value: CommunityHubScreen(), child: Text('Topluluk ve PT talebi')),
                PopupMenuItem(value: PtMessagingScreen(), child: Text('PT mesajları')),
                PopupMenuItem(value: MemberGrowthHubScreen(), child: Text('Spor ve aktivite')),
                PopupMenuItem(value: MemberExerciseLogScreen(), child: Text('Egzersiz kaydı')),
                PopupMenuItem(value: WeeklyServicePlanScreen(), child: Text('Haftalık plan')),
                PopupMenuItem(value: Scaffold(appBar: AppBar(title: const Text('Antrenman geçmişi')), body: const MemberWorkoutHistoryTab()), child: const Text('Antrenman geçmişi')),
                PopupMenuItem(value: MemberStrengthLeagueScreen(), child: Text('Kuvvet ligi')),
                PopupMenuItem(value: MemberPricingScreen(), child: Text('Salon fiyatları')),
              ],
            ),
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
              if (value == 'refresh') ref.invalidate(memberDashboardProvider);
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
              _MembershipCard(data: data),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.groups_2_outlined,
                      label: 'Salon doluluğu',
                      value: data.occupancyPercent == null ? '—' : '%${data.occupancyPercent}',
                      hint: 'Anlık durum',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.event_available_outlined,
                      label: 'Kalan süre',
                      value: data.remainingDays == null ? '—' : '${data.remainingDays} gün',
                      hint: 'Üyelik',
                    ),
                  ),
                ],
              ),
              if (data.error != null) ...[
                const SizedBox(height: 12),
                _InlineError(message: data.error!),
              const MemberAttendanceAction(),
              ],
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.restaurant_outlined,
                      label: 'Beslenme',
                      onTap: () => _open(context, const MemberNutritionScreen()),
                    ),
                  ),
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
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.panel,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppTheme.line),
                ),
                child: const Row(
                  children: [
                    _IconBadge(icon: Icons.local_fire_department_outlined),
                    SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'İstikrar başarı getirir',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Antrenmanını ve gelişimini takip etmeyi unutma.',
                            style: TextStyle(color: AppTheme.muted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
                  ],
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
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'H2H FITNESS',
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          Text(
            'ÜYE ALANI',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 7,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
            ),
          ),
        ],
      ),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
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
          Row(
            children: [
              const Text(
                'Üyeliğini aktif tut',
                style: TextStyle(color: AppTheme.muted, fontSize: 9.5),
              ),
              const Spacer(),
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

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
  });

  final IconData icon;
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppTheme.panel,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppTheme.lime, size: 21),
        const SizedBox(height: 13),
        Text(
          value,
          style: const TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
        Text(hint, style: const TextStyle(color: AppTheme.muted, fontSize: 9)),
      ],
    ),
  );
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

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: AppTheme.lime.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: AppTheme.lime, size: 23),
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
