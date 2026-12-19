import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/adaptive_role_scaffold.dart';

void main() {
  testWidgets('management navigation changes layout without changing routes', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var selected = -1;
    final app = MaterialApp(home: AdaptiveRoleScaffold(appBar: AppBar(title: const Text('Yönetim')), body: const Center(child: Text('Panel')), destinations: const [NavigationDestination(icon: Icon(Icons.home), label: 'Genel'), NavigationDestination(icon: Icon(Icons.people), label: 'Personel')], onSelected: (index) => selected = index));
    tester.view.physicalSize = const Size(1200,800);
    await tester.pumpWidget(app);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Personel'));
    expect(selected, 1);
    tester.view.physicalSize = const Size(400,800);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
