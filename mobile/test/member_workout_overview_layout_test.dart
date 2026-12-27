import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/core/widgets/glass_bottom_bar.dart';
import 'package:gym_app/features/member/member_workout_screen.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
          'üye programları ve alt menü $width genişlikte ve $scale ölçekte',
          (tester) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final today = DateTime.now().toUtc().add(const Duration(hours: 3));
        var requested = 0;
        var loaded = 0;
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: MemberWorkoutScreen(
              onRequestProgram: () => requested++,
              loadPrograms: () async {
                loaded++;
                return [
                  {
                    'name': 'Kuvvet programı',
                    'starts_on': today.toIso8601String().split('T').first,
                    'active': true,
                    'days': const [],
                  },
                  {
                    'name': 'Önceki program',
                    'starts_on': '2025-01-01',
                    'active': false,
                    'days': const [
                      {
                        'day_number': 1,
                        'title': 'Pazartesi',
                        'workout_items': [
                          {
                            'id': 'row',
                            'exercises': {'name': 'Upright Row'},
                            'target_sets': 2,
                            'target_reps': 10
                          },
                        ]
                      },
                    ],
                  },
                ];
              },
            ),
            bottomNavigationBar: GlassBottomBar(
              topIndicator: true,
              selectedIndex: 1,
              tabs: const [
                (label: 'Ana', icon: Icons.home_outlined),
                (label: 'Antrenman', icon: Icons.fitness_center),
                (label: 'Beslenme', icon: Icons.restaurant),
                (label: 'Mesajlar', icon: Icons.chat_bubble_outline),
                (label: 'Takvim', icon: Icons.calendar_today),
                (label: 'Profil', icon: Icons.person_outline),
              ],
              onSelected: (_) {},
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('AKTİF PROGRAM'), findsOneWidget);
        expect(find.text('Antrenmanı Görüntüle'), findsOneWidget);
        expect(find.text('Antrenman').hitTestable(), findsOneWidget);
        final request = find.text('+ Yeni Program Ekle');
        await tester.scrollUntilVisible(request.hitTestable(), 100);
        await tester.tap(request);
        expect(requested, 1);
        final previous = find.text('Önceki program');
        await tester.scrollUntilVisible(previous.hitTestable(), 100);
        await tester.tap(previous);
        await tester.pumpAndSettle();
        expect(find.text('Upright Row'), findsOneWidget);
        expect(find.byTooltip('Set kaydet'), findsNothing);
        expect(tester.takeException(), isNull);
        expect(loaded, 1);
      });
    }
  }
}
