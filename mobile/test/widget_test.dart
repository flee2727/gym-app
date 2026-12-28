import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app.dart';
import 'package:gym_app/core/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return first > second
      ? (first + .05) / (second + .05)
      : (second + .05) / (first + .05);
}

void main() {
  test('warm palette keeps text and status indicators readable', () {
    const pairs = [
      (AppTheme.onAccent, AppTheme.accent),
      (AppTheme.ink, AppTheme.canvas),
      (AppTheme.muted, AppTheme.canvas),
      (AppTheme.muted, AppTheme.panel),
      (AppTheme.sageInk, AppTheme.panelRaised),
      (AppTheme.ink, AppTheme.sage),
      (AppTheme.success, AppTheme.panel),
      (AppTheme.warning, AppTheme.panel),
      (AppTheme.danger, AppTheme.panel),
    ];
    for (final (foreground, background) in pairs) {
      expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('shows setup guidance when Supabase is not configured', (tester) async {
    await tester.pumpWidget(const GymApp());
    expect(find.textContaining('Supabase bağlantısı ayarlanmamış'), findsOneWidget);
  });
}
