import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/features/owner/owner_operations_screen.dart';

void main() {
  for (final width in [320.0, 360.0, 393.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('operation cards equal and fit $width scale $scale', (tester) async {
        tester.view.physicalSize = Size(width, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        Future<List<Map<String, dynamic>>> empty() async => [];
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: OwnerOperationsScreen(loadFreezes: empty, loadComplaints: empty, loadClasses: empty),
        ));
        await tester.pumpAndSettle();
        final first = find.ancestor(of: find.text('Grup dersleri').first, matching: find.byType(Card)).first;
        final second = find.ancestor(of: find.text('Duyuru yayınla'), matching: find.byType(Card)).first;
        final third = find.ancestor(of: find.text('Üyelik ve paketler'), matching: find.byType(Card)).first;
        expect(tester.getSize(first), equals(tester.getSize(second)));
        expect(tester.getSize(first), equals(tester.getSize(third)));
        final error = tester.takeException();
        if (error is FlutterError) {
          for (final diagnostic in error.diagnostics) {
            debugPrint(diagnostic.toStringDeep());
          }
        }
        expect(error, isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
