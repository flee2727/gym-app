import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/widgets/startup_splash.dart';

void main() {
  testWidgets('startup slogan fits narrow accessible screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(builder:(context,child)=>MediaQuery(
      data:MediaQuery.of(context).copyWith(textScaler:const TextScaler.linear(2)),
      child:child!,
    ),home:const StartupSplash(message:'Bağlantı hazırlanıyor…')));
    await tester.pump(StartupSplash.minimumDuration);
    expect(find.text('EN İYİSİNİN BİR İYİSİ'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
