import '../../core/widgets/app_motion.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

class MemberNutritionScreen extends StatefulWidget {
  const MemberNutritionScreen({super.key});
  @override
  State<MemberNutritionScreen> createState() => _MemberNutritionScreenState();
}

class _MemberNutritionScreenState extends State<MemberNutritionScreen> {
  late Future<({bool hasPt, bool consent})> _access;
  late Future<List<Map<String, dynamic>>> _meals;
  late Future<int> _water;
  late Future<List<Map<String, dynamic>>> _plans;
  final _description = TextEditingController();
  String _type = 'breakfast';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _refresh() {
    _access = _loadAccess();
  }

  Future<({bool hasPt, bool consent})> _loadAccess() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return (hasPt: false, consent: false);
    final hasPt = await client.rpc<bool>('member_has_active_pt', params: {'target_member': uid});
    if (!hasPt) return (hasPt: false, consent: false);
    final consent = await client.rpc<bool>('has_current_health_consent', params: {'target_member': uid});
    if (consent && mounted && client.auth.currentUser?.id == uid) {
      _meals = _loadMeals();
      _water = _loadWater();
      _plans = _loadPlans();
    }
    return (hasPt: hasPt, consent: consent);
  }

  Future<void> _acceptConsent() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Beslenme ve sağlık verileri'),
        content: const Text(
          'Su ve öğün kayıtlarının, beslenme takibini sağlamak ve yetkili salon '
          'personelinin sana destek olabilmesi için işlenmesine açık rıza '
          'veriyorum. Bu seçim isteğe bağlıdır. Rızanı Profil ekranından geri alabilirsin.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Açık rıza ver')),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.rpc<void>('accept_member_nutrition_consent');
      if (mounted) setState(_refresh);
    } catch (error) {
      if (mounted) _saveError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _saveError(Object error) {
    if (error is PostgrestException && (error.code == 'PGRST202' || error.code == '42883')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Canlı beslenme kurulumu eksik. Salon yöneticisine bildir.')),
      );
      return;
    }
    final denied = error is PostgrestException && error.code == '42501';
    if (denied) setState(_refresh);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(denied
          ? 'Aktif PT atamanı ve sağlık verisi iznini kontrol et.'
          : 'İşlem tamamlanamadı. Bağlantını kontrol edip tekrar dene.'),
    ));
  }

  Future<List<Map<String, dynamic>>> _loadPlans() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final rows = await Supabase.instance.client
        .from('nutrition_plans')
        .select('id,name,notes,version_number,starts_on,ends_on,nutrition_plan_items(id,meal_type,title,description,calories,protein_g,carbs_g,fat_g)')
        .eq('member_id', uid)
        .eq('active', true)
        .order('starts_on', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> _loadMeals() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final rows = await Supabase.instance.client
        .from('meals')
        .select('id,meal_type,description,eaten_at,meal_analyses(calories,protein_g,carbs_g,fat_g,ai_comment)')
        .eq('member_id', uid)
        .order('eaten_at', ascending: false)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<int> _loadWater() async {
    final uid = Supabase.instance.client.auth.currentUser!.id;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    final end = DateTime(now.year, now.month, now.day + 1).toUtc().toIso8601String();
    final rows = await Supabase.instance.client
        .from('water_logs')
        .select('amount_ml')
        .eq('member_id', uid)
        .gte('logged_at', start).lt('logged_at', end);
    return rows.fold<int>(0, (sum, row) => sum + (row['amount_ml'] as num).toInt());
  }

  Future<void> _addMeal() async {
    if (_description.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser!.id;
      final meal = await client
          .from('meals')
          .insert({'member_id': uid, 'meal_type': _type, 'description': _description.text.trim()})
          .select('id')
          .single();
      if (!mounted) return;
      _description.clear();
      setState(() => _meals = _loadMeals());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Öğün kaydedildi.')),
      );
      unawaited(_analyzeMeal(client, meal['id'] as String));
    } catch (error) {
      if (mounted) _saveError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyzeMeal(SupabaseClient client, String mealId) async {
    try {
      await client.functions.invoke('meal-analysis', body: {'meal_id': mealId});
      if (mounted && client.auth.currentUser != null) {
        setState(() => _meals = _loadMeals());
      }
    } catch (_) {
      // Saving the meal is independent of the optional analysis service.
    }
  }

  Future<void> _addWater(int ml) async {
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.from('water_logs').insert({
        'member_id': Supabase.instance.client.auth.currentUser!.id,
        'amount_ml': ml,
      });
      if (mounted) setState(() => _water = _loadWater());
    } catch (error) {
      if (mounted) _saveError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(String value) => const {
        'breakfast': 'Kahvaltı',
        'lunch': 'Öğle',
        'dinner': 'Akşam',
        'snack': 'Ara öğün',
      }[value] ?? value;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 18,
          title: const _NutritionBrand(),
          actions: [
            IconButton(
              onPressed: () => setState(_refresh),
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Yenile',
            ),
          ],
        ),
        body: FutureBuilder<({bool hasPt, bool consent})>(
          future: _access,
          builder: (context, assignment) {
            if (assignment.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (assignment.hasError) {
              return _CenteredMessage(
                icon: Icons.wifi_off_rounded,
                title: 'Bağlantı kurulamadı',
                message: 'PT ataması kontrol edilemedi. İnternet bağlantını kontrol edip yeniden dene.',
                action: OutlinedButton.icon(
                  onPressed: () => setState(_refresh),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar dene'),
                ),
              );
            }
            if (assignment.data?.hasPt != true) {
              return const _CenteredMessage(
                icon: Icons.lock_outline_rounded,
                title: 'Beslenme alanı PT üyelerine özel',
                message: 'Aktif PT ataman olduğunda sana özel beslenme planı, öğün ve su takibi burada açılır.',
              );
            }
            if (assignment.data?.consent != true) {
              return _CenteredMessage(
                icon: Icons.privacy_tip_outlined,
                title: 'Sağlık verisi izni',
                message: 'Su ve öğün kayıtları için açık rıza gerekiyor.',
                action: OutlinedButton(
                  onPressed: _busy ? null : _acceptConsent,
                  child: const Text('İzin metnini oku'),
                ),
              );
            }
            return _buildContent(context);
          },
        ),
      );

  Widget _buildContent(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          const Text(
            'BUGÜN',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 7),
          Text('Beslenme', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          const Text(
            'Su, öğün ve planların tek ekranda.',
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          _WaterCard(
            water: _water,
            busy: _busy,
            onAdd: _addWater,
          ),
          const SizedBox(height: 18),
          _SectionTitle(title: 'Diyetisyenimin planı', trailing: 'PT planı'),
          const SizedBox(height: 9),
          _PlansList(plans: _plans),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Öğün ekle'),
          const SizedBox(height: 9),
          _MealForm(
            type: _type,
            description: _description,
            busy: _busy,
            onTypeChanged: (value) => setState(() => _type = value),
            onSubmit: _addMeal,
          ),
          const SizedBox(height: 20),
          const _SectionTitle(title: 'Son öğünler'),
          const SizedBox(height: 9),
          _MealsList(meals: _meals, label: _label),
        ],
      );

}

class _NutritionBrand extends StatelessWidget {
  const _NutritionBrand();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.lime.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.lime.withValues(alpha: 0.25)),
            ),
            child: const Icon(Icons.restaurant_outlined, color: AppTheme.lime, size: 17),
          ),
          const SizedBox(width: 10),
          const Text(
            'BESLENMEM',
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      );
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({required this.water, required this.busy, required this.onAdd});
  final Future<int> water;
  final bool busy;
  final ValueChanged<int> onAdd;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.panelRaised, AppTheme.panel],
          ),
          border: Border.all(color: AppTheme.blue.withValues(alpha: 0.25)),
        ),
        child: FutureBuilder<int>(
          future: water,
          builder: (context, snapshot) {
            final ml = snapshot.data ?? 0;
            final liters = (ml / 1000).toStringAsFixed(2).replaceAll('.', ',');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _SoftIcon(icon: Icons.water_drop_outlined, color: AppTheme.blue),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'SU TAKİBİ',
                        style: TextStyle(
                          color: AppTheme.blue,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    Text(
                      snapshot.connectionState == ConnectionState.waiting ? '...' : 'Bugün',
                      style: const TextStyle(color: AppTheme.muted, fontSize: 9),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      liters,
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontSize: 42,
                        height: 0.85,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 3),
                      child: Text('/ 2,00 L', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  children: List.generate(5, (index) {
                    final filled = ((ml / 250).floor() - index) >= 1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Container(
                        width: 31,
                        height: 36,
                        decoration: BoxDecoration(
                          color: filled ? AppTheme.blue.withValues(alpha: 0.24) : AppTheme.panelRaised,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: filled ? AppTheme.blue.withValues(alpha: 0.45) : AppTheme.line,
                          ),
                        ),
                        child: Icon(
                          Icons.water_drop_outlined,
                          size: 15,
                          color: filled ? AppTheme.blue : AppTheme.muted,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : () => onAdd(250),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('+250 ml'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: busy ? null : () => onAdd(500),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('+500 ml'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
}

class _PlansList extends StatelessWidget {
  const _PlansList({required this.plans});
  final Future<List<Map<String, dynamic>>> plans;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: plans,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator(minHeight: 2);
          }
          if (snapshot.hasError) {
            return const _EmptyCard(message: 'Beslenme planı yüklenemedi.');
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const _EmptyCard(message: 'Henüz sana özel bir beslenme planı atanmadı.');
          }
          return Column(
            children: rows.map((plan) {
              final items = List<Map<String, dynamic>>.from(plan['nutrition_plan_items'] ?? []);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.panel,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: ExpansionTile(
                    expansionAnimationStyle: AnimationStyle(
                      duration: motionDuration(context, 230),
                      reverseDuration: motionDuration(context, 170),
                      curve: Curves.easeOutCubic,
                    ),
                    shape: const RoundedRectangleBorder(),
                    collapsedShape: const RoundedRectangleBorder(),
                    iconColor: AppTheme.lime,
                    collapsedIconColor: AppTheme.muted,
                    leading: const _SoftIcon(icon: Icons.assignment_turned_in_outlined, color: AppTheme.lime),
                    title: Text(
                      plan['name'] as String? ?? 'Beslenme planı',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    subtitle: Text(
                      'Sürüm ${plan['version_number'] ?? 1} • ${plan['notes'] as String? ?? 'Diyetisyen tarafından atandı'}',
                      style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                    ),
                    children: items.map((item) {
                      final labels = {
                        'breakfast': 'Kahvaltı',
                        'lunch': 'Öğle',
                        'dinner': 'Akşam',
                        'snack': 'Ara öğün',
                      };
                      final macros = [
                        if (item['calories'] != null) '${item['calories']} kcal',
                        if (item['protein_g'] != null) 'P ${item['protein_g']}g',
                        if (item['carbs_g'] != null) 'K ${item['carbs_g']}g',
                        if (item['fat_g'] != null) 'Y ${item['fat_g']}g',
                      ].join(' • ');
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.restaurant_menu_rounded, size: 18),
                        title: Text(
                          '${labels[item['meal_type']] ?? item['meal_type']} • ${item['title']}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${item['description'] ?? ''}${macros.isEmpty ? '' : '\n$macros'}',
                          style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            }).toList(),
          );
        },
      );
}

class _MealForm extends StatelessWidget {
  const _MealForm({
    required this.type,
    required this.description,
    required this.busy,
    required this.onTypeChanged,
    required this.onSubmit,
  });

  final String type;
  final TextEditingController description;
  final bool busy;
  final ValueChanged<String> onTypeChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: 'Öğün türü'),
              items: const [
                DropdownMenuItem(value: 'breakfast', child: Text('Kahvaltı')),
                DropdownMenuItem(value: 'lunch', child: Text('Öğle')),
                DropdownMenuItem(value: 'dinner', child: Text('Akşam')),
                DropdownMenuItem(value: 'snack', child: Text('Ara öğün')),
              ],
              onChanged: (value) => onTypeChanged(value ?? 'breakfast'),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Yediklerini yaz',
                hintText: 'Örn. yumurta, peynir, tam buğday ekmeği',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: busy ? null : onSubmit,
              icon: const Icon(Icons.add_rounded),
              label: Text(busy ? 'Kaydediliyor...' : 'Öğünü kaydet'),
            ),
          ],
        ),
      );
}

class _MealsList extends StatelessWidget {
  const _MealsList({required this.meals, required this.label});
  final Future<List<Map<String, dynamic>>> meals;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: meals,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
          }
          if (snapshot.hasError) {
            return const _EmptyCard(message: 'Öğün geçmişi yüklenemedi.');
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) return const _EmptyCard(message: 'Henüz öğün kaydı yok.');
          return Column(
            children: rows.map((meal) {
              final analyses = meal['meal_analyses'] as List? ?? [];
              final analysis = analyses.isEmpty ? null : analyses.first as Map?;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.panel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Row(
                    children: [
                      const _SoftIcon(icon: Icons.restaurant_rounded, color: AppTheme.lime),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label(meal['meal_type'] as String),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              meal['description'] as String? ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        analysis == null ? 'Bekliyor' : '${analysis['calories'] ?? '—'} kcal',
                        style: TextStyle(
                          color: analysis == null ? AppTheme.muted : AppTheme.lime,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 17)),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w700),
            ),
        ],
      );
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.20)),
        ),
        child: Icon(icon, color: color, size: 17),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.line),
        ),
        child: Text(message, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      );
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.panel,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: AppTheme.lime, size: 40),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11.5, height: 1.55),
                ),
                if (action != null) ...[const SizedBox(height: 16), action!],
              ],
            ),
          ),
        ),
      );
}
