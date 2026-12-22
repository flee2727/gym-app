import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/member/member_strength_league_screen.dart';

void main() {
  testWidgets(
      'strength league keeps its feature and text without a dumbbell emblem',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MemberStrengthLeagueScreen(
        loadEvents: () async =>
            (events: <Map<String, dynamic>>[], joined: <String>{}),
        leaderboardPanel: const SizedBox.shrink(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('H2H topluluğu'), findsOneWidget);
    expect(find.text('Salon etkinliklerini keşfet, istersen katıl.'),
        findsOneWidget);
    expect(find.text('Yaklaşan etkinlikler'), findsOneWidget);
    expect(find.text('Katılacaklarım'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
