import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/app_motion.dart';
import 'package:gym_app/core/widgets/glass_bottom_bar.dart';

void main() {
  testWidgets('metric counts up and settles on the real value', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: MotionValue('%26')),
    ));
    expect(find.text('%0'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('%26'), findsOneWidget);
  });

  testWidgets('reduced motion shows final values and disables tab movement',
      (tester) async {
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: const MotionReveal(child: MotionValue('48 gün kaldı')),
        bottomNavigationBar: GlassBottomBar(
          selectedIndex: 0,
          onSelected: (index) => selected = index,
          tabs: const [
            (label: 'Ana', icon: Icons.home),
            (label: 'Profil', icon: Icons.person),
          ],
        ),
      ),
    ));
    expect(find.text('48 gün kaldı'), findsOneWidget);
    final indicator = tester.widget<AnimatedAlign>(find.byType(AnimatedAlign));
    expect(indicator.duration, Duration.zero);
    await tester.tap(find.text('Profil'));
    expect(selected, 1);
  });
}
