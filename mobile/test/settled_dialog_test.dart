import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/settled_dialog.dart';
import 'package:gym_app/core/widgets/success_feedback.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('Dialog result settles (reduceMotion: $reduced)', (tester) async {
      int? result;
      ModalRoute<dynamic>? route;
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: Scaffold(
            body: Builder(builder: (context) => TextButton(
              onPressed: () async {
                result = await showSettledDialog<int>(
                  context: context,
                  builder: (dialogContext) {
                    route = ModalRoute.of(dialogContext);
                    return AlertDialog(
                      title: const Text('Duyuru'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(1),
                          child: const Text('Tamam'),
                        ),
                      ],
                    );
                  },
                );
              },
              child: const Text('Aç'),
            )),
          ),
      ));
      await tester.tap(find.text('Aç'));
      await tester.pumpAndSettle();
      expect(route!.transitionDuration,
          reduced ? Duration.zero : const Duration(milliseconds: 240));
      expect(route!.reverseTransitionDuration,
          reduced ? Duration.zero : const Duration(milliseconds: 160));
      expect(result, isNull);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text('Duyuru'), findsNothing);
      expect(result, 1);
    });
  }

  testWidgets('Success feedback is dismissible and respects theme', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => TextButton(
          onPressed: () => showSuccessFeedback(context, 'Randevu talebi gönderildi.'),
          child: const Text('Göster'),
        )),
      ),
    ));
    await tester.tap(find.text('Göster'));
    await tester.pumpAndSettle();
    expect(find.text('Randevu talebi gönderildi.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).showCloseIcon, isTrue);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    expect(find.text('Randevu talebi gönderildi.'), findsNothing);
  });
}
