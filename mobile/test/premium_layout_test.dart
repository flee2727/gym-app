import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core/theme/app_theme.dart';
import '../lib/core/widgets/premium_widgets.dart';
import '../lib/core/widgets/role_navigation_bar.dart';
import '../lib/features/member/membership_summary_card.dart';

void main() {
  for (final width in [320.0, 360.0, 430.0]) {
    testWidgets('Compact membership and long movement titles fit at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = false;
      var added = false;
      final now = DateTime.now();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(body: ListView(padding: const EdgeInsets.all(12), children: [
          MembershipSummaryCard(
            title: 'Uzun isimli salon üyelik paketi', status: 'active',
            start: now.subtract(const Duration(days: 5)), end: now.add(const Duration(days: 25)),
            onOpen: () => opened = true,
          ),
          ExerciseCatalogueTile(
            name: 'Uzun isimli hareket açıklaması ve egzersiz adı',
            group: 'Omuz ve üst gövde', icon: Icons.fitness_center,
            description: 'Uzun açıklama metni. Ayrıntı sayfasında tamamı okunabilir.',
            onOpen: () {}, onAdd: () => added = true,
          ),
        ])),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('25 gün'), findsOneWidget);
      expect(tester.getSize(find.byType(MembershipSummaryCard)).height, lessThan(230));
      await tester.tap(find.byTooltip('Üyelik kartı'));
      await tester.tap(find.byTooltip('Antrenmana ekle'));
      expect(opened, isTrue);
      expect(added, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Quick action wraps large text and routes tap at 320dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var tapped = false;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(body: ListView(children: [
        PremiumQuickAction(icon: Icons.calendar_view_week, title: 'Haftalık programım',
          subtitle: 'Randevu ve görüşmeler', onTap: () => tapped = true),
      ])),
    ));
    await tester.tap(find.text('Haftalık programım'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    testWidgets('Editorial photo and long labels fit at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = false;
      await tester.pumpWidget(MaterialApp(theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [
          const GymEditorialBanner(title: 'Merhaba, uzun isimli salon üyesi',
            subtitle: 'Salonun ve haftalık programların'),
          GymEditorialBanner(title: 'Hareket kütüphanesi',
            subtitle: 'Kas gruplarına göre hareketleri keşfet', catalogue: true,
            onTap: () => opened = true),
        ])),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNWidgets(2));
      await tester.tap(find.text('Hareket kütüphanesi'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Expired membership has no progress indicator', (tester) async {
    final now = DateTime.now();
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: Scaffold(body: MembershipSummaryCard(
      status: 'active', start: now.subtract(const Duration(days: 30)), end: now.subtract(const Duration(days: 1)),
    ))));
    expect(find.text('0 gün'), findsOneWidget);
    expect(find.text('Süresi doldu'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Editorial banner and navigation survive narrow display', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: Scaffold(
      body: const SingleChildScrollView(child: GymEditorialBanner(title: 'Merhaba, uzun kullanıcı adı', subtitle: 'Hareket kütüphanesi', catalogue: true)),
      bottomNavigationBar: RoleNavigationBar(currentIndex: 0, onSelected: (_) {},
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Ana Sayfa'),
          NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Antrenman'),
          NavigationDestination(icon: Icon(Icons.insights), label: 'Gelişim'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
          NavigationDestination(icon: Icon(Icons.sell), label: 'Paketler'),
        ]),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
