import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/theme/app_theme.dart';
import 'package:gym_app/features/owner/owner_announcement_sheet.dart';

void main() {
  testWidgets('validates, retains the draft after failure, and publishes once',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final attempts = <(String, String)>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.warm,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(1.5),
          viewInsets: const EdgeInsets.only(bottom: 140),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => OwnerAnnouncementSheet(
                onPublish: (title, body) async {
                  attempts.add((title, body));
                  if (attempts.length == 1) throw StateError('offline');
                },
              ),
            ),
            child: const Text('Duyuru yayınla'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Duyuru yayınla'));
    await tester.pumpAndSettle();

    final title = find.byType(TextFormField).first;
    final body = find.byType(TextFormField).last;
    final publish = find.widgetWithText(FilledButton, 'Yayınla');
    expect(
        tester.widget<TextField>(find.byType(TextField).first).maxLength, 60);
    expect(
        tester.widget<TextField>(find.byType(TextField).last).maxLength, 500);

    Future<void> tapPublish() async {
      await tester.ensureVisible(publish);
      await tester.pumpAndSettle();
      await tester.tap(publish);
      await tester.pumpAndSettle();
    }

    await tapPublish();
    expect(attempts, isEmpty);
    expect(find.text('Başlığı yaz.'), findsOneWidget);
    expect(find.text('Duyuru metnini yaz.'), findsOneWidget);

    await tester.enterText(title, ' Yeni ders ');
    await tester.enterText(body, ' Ders cumartesi saat 10.00’da. ');
    await tapPublish();
    expect(find.text('Duyuru yayınlanamadı. Tekrar deneyebilirsin.'),
        findsOneWidget);
    expect(find.text(' Yeni ders '), findsOneWidget);

    await tapPublish();
    expect(attempts,
        List.filled(2, ('Yeni ders', 'Ders cumartesi saat 10.00’da.')));
    expect(find.byType(OwnerAnnouncementSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
