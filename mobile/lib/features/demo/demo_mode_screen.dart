import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class DemoModeScreen extends StatefulWidget {
  const DemoModeScreen({super.key});

  @override
  State<DemoModeScreen> createState() => _DemoModeScreenState();
}

class _DemoModeScreenState extends State<DemoModeScreen> {
  int _roleIndex = 0;
  int _tabIndex = 0;

  static const _roles = ['Üye', 'Antrenör', 'Diyetisyen', 'Resepsiyon', 'Yönetici'];
  static const _tabs = [
    [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
      NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Program'),
      NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil')],
    [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
      NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Üyeler'),
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Takvim')],
    [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
      NavigationDestination(icon: Icon(Icons.restaurant_menu_outlined), selectedIcon: Icon(Icons.restaurant_menu), label: 'Planlar'),
      NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Üyeler')],
    [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
      NavigationDestination(icon: Icon(Icons.qr_code_scanner), label: 'Girişler'),
      NavigationDestination(icon: Icon(Icons.credit_card_outlined), label: 'Üyelik')],
    [NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
      NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Üyeler'),
      NavigationDestination(icon: Icon(Icons.analytics_outlined), label: 'Raporlar')],
  ];

  String get _roleTitle => _roles[_roleIndex];

  @override
  Widget build(BuildContext context) {
    final destinations = _tabs[_roleIndex];
    return Scaffold(
      appBar: AppBar(
        title: const Text('H2H FITNESS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                border: Border.all(color: AppTheme.white),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text('DEMO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
            )),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppTheme.panelRaised,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppTheme.surfaceBorder),
              ),
              child: const Row(children: [
                Icon(Icons.visibility_outlined, color: AppTheme.white, size: 19),
                SizedBox(width: 10),
                Expanded(child: Text('Demo modu • Örnek veriler gösterilir. Gerçek hesap veya salon verisi kullanılmaz.',
                  style: TextStyle(color: AppTheme.white, fontSize: 11, height: 1.35))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('DENEYİMİ SEÇ', style: TextStyle(color: AppTheme.muted, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                const SizedBox(height: 9),
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _roles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (context, index) => ChoiceChip(
                      label: Text(_roles[index]),
                      selected: _roleIndex == index,
                      onSelected: (_) => setState(() { _roleIndex = index; _tabIndex = 0; }),
                      selectedColor: AppTheme.white,
                      backgroundColor: AppTheme.panel,
                      side: const BorderSide(color: AppTheme.surfaceBorder),
                      labelStyle: TextStyle(
                        color: _roleIndex == index ? AppTheme.navy : AppTheme.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildPage()),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex.clamp(0, destinations.length - 1).toInt(),
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: destinations,
      ),
    );
  }

  Widget _buildPage() {
    if (_tabIndex == 1) {
      if (_roleIndex == 0) return _programPage();
      if (_roleIndex == 1 || _roleIndex == 2 || _roleIndex == 4) return _peoplePage();
      if (_roleIndex == 3) return _checkinsPage();
    }
    if (_tabIndex == 2) {
      if (_roleIndex == 0) return _profilePage();
      if (_roleIndex == 1) return _schedulePage();
      if (_roleIndex == 2) return _peoplePage();
      if (_roleIndex == 3) return _membershipPage();
      return _reportsPage();
    }
    return _overviewPage();
  }

  Widget _overviewPage() {
    final isMember = _roleIndex == 0;
    final title = isMember ? 'Merhaba, Deniz' : 'İyi günler, $_roleTitle';
    final subtitle = isMember ? 'Bugünkü hedeflerine bir adım daha yaklaş.' : 'Salonunun bugünkü görünümü.';
    final stats = switch (_roleIndex) {
      0 => [('ANTRENMAN', '3 / 4', Icons.fitness_center), ('AKTİF GÜN', '12', Icons.local_fire_department_outlined), ('HEDEF', '%78', Icons.track_changes)],
      1 => [('AKTİF ÜYE', '24', Icons.groups_outlined), ('BUGÜN', '6 seans', Icons.calendar_today_outlined), ('TAMAMLANAN', '18', Icons.check_circle_outline)],
      2 => [('AKTİF PLAN', '31', Icons.restaurant_menu), ('KONTROL', '8', Icons.monitor_weight_outlined), ('TAKİP', '12', Icons.insights_outlined)],
      3 => [('BUGÜN GİRİŞ', '86', Icons.login), ('BEKLEYEN', '4', Icons.pending_actions), ('YENİ KAYIT', '3', Icons.person_add_alt_1)],
      _ => [('AKTİF ÜYE', '248', Icons.groups_outlined), ('PERSONEL', '12', Icons.badge_outlined), ('AYLIK DOLULUK', '%82', Icons.insights_outlined)],
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        Text(title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: -.5)),
        const SizedBox(height: 5),
        Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
        const SizedBox(height: 20),
        if (isMember) _featuredWorkout(),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 9,
          mainAxisSpacing: 9,
          childAspectRatio: .92,
          children: stats.map((item) => _statCard(item.$1, item.$2, item.$3)).toList(),
        ),
        const SizedBox(height: 18),
        _sectionTitle(isMember ? 'BUGÜNÜN PROGRAMI' : 'GÜNÜN AKIŞI', 'TÜMÜNÜ GÖR'),
        const SizedBox(height: 10),
        if (isMember) ...[
          _listTile(Icons.fitness_center, 'Üst vücut antrenmanı', '18:30 • 45 dakika', 'PLANLANDI'),
          _listTile(Icons.restaurant_outlined, 'Beslenme hatırlatması', 'Akşam öğünü • 20:00', 'HATIRLATMA'),
        ] else ...[
          _listTile(Icons.calendar_today_outlined, 'Akşam yoğunluğu', '17:00 – 20:00 • 42 rezervasyon', 'YOĞUN'),
          _listTile(Icons.notifications_none, 'Haftalık değerlendirme', 'Yarın • 10:30', 'TAKVİM'),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppTheme.surfaceBorder)),
          child: const Row(children: [
            Icon(Icons.auto_awesome_outlined, color: AppTheme.white, size: 23),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('H2H AKILLI ASİSTAN', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: .6)),
              SizedBox(height: 4),
              Text('Antrenman, gelişim ve salon yönetimi tek yerde.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
            ])),
            Icon(Icons.arrow_forward_ios, color: AppTheme.muted, size: 14),
          ]),
        ),
      ],
    );
  }

  Widget _featuredWorkout() => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF303030), Color(0xFF151515)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.surfaceBorder),
    ),
    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('BUGÜNÜN ANTRENMANI', style: TextStyle(color: AppTheme.muted, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
      SizedBox(height: 9),
      Text('Üst Vücut • Güç', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
      SizedBox(height: 7),
      Row(children: [Icon(Icons.schedule, size: 15, color: AppTheme.muted), SizedBox(width: 5), Text('45 dk', style: TextStyle(color: AppTheme.muted, fontSize: 12)), SizedBox(width: 15), Icon(Icons.bolt, size: 15, color: AppTheme.muted), SizedBox(width: 5), Text('6 hareket', style: TextStyle(color: AppTheme.muted, fontSize: 12))]),
    ]),
  );

  Widget _statCard(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppTheme.surfaceBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Icon(icon, color: AppTheme.muted, size: 19),
      Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
      Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: .4)),
    ]),
  );

  Widget _sectionTitle(String title, String action) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: .5)),
    Text(action, style: const TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .7)),
  ]);

  Widget _listTile(IconData icon, String title, String subtitle, String tag) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(15), border: Border.all(color: AppTheme.surfaceBorder)),
    child: Row(children: [
      Container(width: 38, height: 38, decoration: BoxDecoration(color: AppTheme.panelRaised, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 19, color: AppTheme.white)),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(fontSize: 10, color: AppTheme.muted)),
      ])),
      Text(tag, style: const TextStyle(fontSize: 8, color: AppTheme.muted, fontWeight: FontWeight.w900)),
    ]),
  );

  Widget _programPage() => _simpleList('ANTRENMAN PROGRAMI', [
    ('Isınma ve mobilite', '8 dakika • Tamamlandı', Icons.accessibility_new),
    ('Göğüs press', '3 set × 12 tekrar', Icons.fitness_center),
    ('Lat pulldown', '3 set × 12 tekrar', Icons.fitness_center),
    ('Omuz press', '3 set × 10 tekrar', Icons.fitness_center),
    ('Soğuma', '5 dakika', Icons.self_improvement),
  ]);

  Widget _peoplePage() => _simpleList('ÖRNEK ÜYE LİSTESİ', [
    ('Deniz Yılmaz', 'Aktif üyelik • Son ziyaret bugün', Icons.person_outline),
    ('Ece Demir', 'PT planı • Son ziyaret dün', Icons.person_outline),
    ('Mert Kaya', 'Aktif üyelik • Son ziyaret bugün', Icons.person_outline),
    ('Selin Arslan', 'Beslenme takibi • Son ziyaret 2 gün önce', Icons.person_outline),
  ]);

  Widget _schedulePage() => _simpleList('BUGÜNKÜ SEANSLAR', [
    ('09:00 • Fonksiyonel antrenman', '6 katılımcı', Icons.groups_outlined),
    ('13:30 • Bireysel seans', 'Deniz Yılmaz', Icons.person_outline),
    ('17:00 • Kuvvet antrenmanı', '8 katılımcı', Icons.groups_outlined),
  ]);

  Widget _checkinsPage() => _simpleList('SON GİRİŞLER', [
    ('Deniz Yılmaz', '09:12 • Giriş başarılı', Icons.login),
    ('Ece Demir', '09:08 • Giriş başarılı', Icons.login),
    ('Mert Kaya', '08:56 • Giriş başarılı', Icons.login),
  ]);

  Widget _membershipPage() => _simpleList('ÜYELİK İŞLEMLERİ', [
    ('Yeni üyelik başvurusu', '3 örnek başvuru bekliyor', Icons.person_add_alt_1),
    ('Yenileme hatırlatmaları', 'Bu hafta 12 üyelik yenileniyor', Icons.autorenew),
    ('Paketler', 'Standart • Plus • Premium', Icons.card_membership),
  ]);

  Widget _reportsPage() => _simpleList('SALON RAPORLARI', [
    ('Üye devamlılığı', 'Son 30 gün • %86', Icons.show_chart),
    ('Doluluk oranı', 'Bu ay • %82', Icons.analytics_outlined),
    ('Yeni üyelikler', 'Bu ay • 34 kayıt', Icons.person_add_alt_1),
  ]);

  Widget _profilePage() => _simpleList('DEMO ÜYE PROFİLİ', [
    ('Deniz Yılmaz', 'Örnek üye hesabı', Icons.person_outline),
    ('Üyelik', 'Plus • 30 gün örnek süre', Icons.card_membership),
    ('Hedef', 'Düzenli antrenman', Icons.track_changes),
  ]);

  Widget _simpleList(String title, List<(String, String, IconData)> items) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
    children: [
      Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: .4)),
      const SizedBox(height: 14),
      ...items.map((item) => _listTile(item.$3, item.$1, item.$2, 'ÖRNEK')),
      const SizedBox(height: 12),
      const Text('Bu ekrandaki kayıtlar yalnızca demo amaçlıdır.', style: TextStyle(color: AppTheme.muted, fontSize: 11)),
    ],
  );
}
