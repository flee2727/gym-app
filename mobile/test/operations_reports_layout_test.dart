import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/owner/operations_reports_screen.dart';

void main() {
  for (final width in [320.0, 360.0, 393.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('daily reports fit at $width and text scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: OperationsReportsScreen(
            loadDaily: (_) async => {'checkins_count': 1, 'checkouts_count': 2,
              'unique_members': 3, 'currently_inside': 4},
            loadClasses: (_) async => [],
          ),
        ));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Şu an içeride'), 200);
        expect(find.text('Şu an içeride'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
