import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/settled_dialog.dart';

void main() {
  testWidgets('controller is disposed only after focused dialog has closed', (tester) async {
    var finished = false;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(body: TextButton(
      onPressed: () async {
        final controller = TextEditingController();
        await showSettledDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          content: TextField(controller: controller),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kapat'))],
        ));
        controller.dispose();
        finished = true;
      },
      child: const Text('Aç'),
    )))));
    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.text('Kapat'));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
    expect(tester.takeException(), isNull);
  });
}
