import '../../core/widgets/app_motion.dart';
import 'member_attendance_action.dart';
import 'member_profile_insights.dart';
import '../community/community_hub_screen.dart';
import 'member_sport_features_screen.dart';
import 'member_exercise_log_screen.dart';
import 'member_pricing_screen.dart';
import 'member_strength_league_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_providers.dart';
import 'member_calendar_screen.dart';
import 'member_dashboard_provider.dart';
import 'member_dashboard_repository.dart';
import 'member_nutrition_screen.dart';
import 'member_notifications_screen.dart';
import 'member_workout_screen.dart';

class MemberHomeScreen extends ConsumerWidget {
  const MemberHomeScreen({super.key, this.attendance});
  final Widget? attendance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(memberDashboardProvider);
    final hasPt = ref.watch(memberPtAccessProvider).asData?.value == true;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 50,
        titleSpacing: 16,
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
            popUpAnimationStyle: AnimationStyle(
              duration: motionDuration(context, 210),
              reverseDuration: motionDuration(context, 140),
              curve: Curves.easeOutCubic,
            ),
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
        loading: () => const MotionSkeleton(label: 'Üye ana ekranı yükleniyor', rows: 3),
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
            padding: EdgeInsets.fromLTRB(16, 7, 16, 24 + MediaQuery.paddingOf(context).bottom),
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
              const SizedBox(height: 6),
              MotionReveal(
                child: Text(
                'Merhaba, ${_firstName(data.name)}.',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: AppTheme.ink,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              ),
              const SizedBox(height: 13),
              MemberTrainingHero(
                title: 'Antrenmanım',
                subtitle: 'Programım',
                image: 'assets/branding/gym_editorial_v2.webp',
                onTap: () => _open(context, const MemberWorkoutScreen()),
              ),
              const SizedBox(height: 14),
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
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasPt) ...[
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.restaurant_outlined,
                          label: 'Beslenme',
                          onTap: () => _open(context, const MemberNutritionScreen()),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.calendar_month_outlined,
                        label: 'Takvim',
                        onTap: () => _open(context, const MemberCalendarScreen()),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('Diğer özellikler', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              for (final (icon, title, screen) in [
                (Icons.groups_outlined, 'Topluluk ve PT talebi', const CommunityHubScreen()),
                (Icons.directions_run_rounded, 'Spor ve aktivite', const MemberGrowthHubScreen()),
                (Icons.fitness_center_rounded, 'Egzersiz kaydı', const MemberExerciseLogScreen()),
                (Icons.history_rounded, 'Antrenman geçmişi', Scaffold(
                  appBar: AppBar(title: const Text('Antrenman geçmişi')),
                  body: const MemberWorkoutHistoryTab(),
                )),
                (Icons.emoji_events_outlined, 'Kuvvet ligi', const MemberStrengthLeagueScreen()),
                (Icons.local_offer_outlined, 'Salon fiyatları', const MemberPricingScreen()),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                      side: const BorderSide(color: AppTheme.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 13),
                      horizontalTitleGap: 10,
                      minLeadingWidth: 32,
                      minTileHeight: 48,
                      leading: Icon(icon, size: 21, color: AppTheme.accent),
                      title: Text(
                        title,
                        style: const TextStyle(
                          color: AppTheme.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.accent,
                      ),
                      onTap: () => _open(context, screen),
                    ),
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
    String upperTr(String text) => text.replaceAll('i', 'İ').toUpperCase();
    return '${upperTr(days[now.weekday - 1])} · ${now.day} ${upperTr(months[now.month - 1])}';
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppTheme.accent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: AppTheme.accent.withValues(alpha: 0.18),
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
            color: AppTheme.onAccent,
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
  final MemberDashboard data;

  @override
  Widget build(BuildContext context) {
    final days = data.remainingDays;
    final active = days != null && days > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.card_membership_outlined,
                color: AppTheme.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Üyelik',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  MotionValue(
                    days == null
                        ? 'Üyelik bilgisi yok'
                        : active
                            ? '$days gün kaldı'
                            : 'Yenileme gerekli',
                    style: const TextStyle(color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (active)
              const Icon(
                Icons.check_circle_outline,
                color: AppTheme.success,
                semanticLabel: 'Aktif',
              ),
          ],
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppTheme.accent, size: 22),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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
