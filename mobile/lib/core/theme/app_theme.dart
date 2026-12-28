import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppTheme {
  static const canvas = Color(0xFFE5C4A9);
  static const accent = Color(0xFF530506);
  static const sage = Color(0xFF969588);
  static const sageInk = Color(0xFF4D4E42);
  static const panel = Color(0xFFF8E8D8);
  static const panelRaised = Color(0xFFEBD7C2);
  static const line = Color(0xFFAB8D7B);
  static const controlBorder = Color(0xFF927562);
  static const onAccent = Color(0xFFFFF1E4);
  static const ink = Color(0xFF281A16);
  static const muted = Color(0xFF624B41);
  static const accentSoft = Color(0xFFEBD0C4);
  static const blue = Color(0xFF405C69);
  static const orange = Color(0xFF87441F);
  static const danger = Color(0xFF972F2B);
  static const warning = Color(0xFF7A4A12);
  static const success = Color(0xFF306142);

  // Existing accent uses follow the brand; success retains its own tone.
  static const lime = accent;
  static const mint = success;
  static const surfaceBorder = line;
  static const radiusCard = 18.0;
  static const radiusControl = 12.0;

  static const displayFont = 'BricolageGrotesque';
  static const bodyFont = 'Manrope';

  static ThemeData get dark => warm;

  static ThemeData get warm {
    final baseText = ThemeData.light().textTheme.apply(
      fontFamily: bodyFont,
      bodyColor: ink,
      displayColor: ink,
    );
    final textTheme = baseText.copyWith(
      displayLarge: baseText.displayLarge?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700, letterSpacing: -1.8),
      displayMedium: baseText.displayMedium?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700, letterSpacing: -1.4),
      displaySmall: baseText.displaySmall?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700, letterSpacing: -1.0),
      headlineLarge: baseText.headlineLarge?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700, letterSpacing: -0.8),
      headlineMedium: baseText.headlineMedium?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700, letterSpacing: -0.6),
      headlineSmall: baseText.headlineSmall?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w600, letterSpacing: -0.4),
      titleLarge: baseText.titleLarge?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w600, letterSpacing: -0.3),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.2),
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accentSoft,
      onPrimaryContainer: accent,
      secondary: sageInk,
      onSecondary: onAccent,
      secondaryContainer: Color(0xFFDFDCCE),
      onSecondaryContainer: sageInk,
      surface: panel,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: controlBorder,
      outlineVariant: line,
      error: danger,
      onError: onAccent,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: bodyFont,
      textTheme: textTheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: panel,
      dividerColor: line,
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: line),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: panel,
        elevation: 0,
        indicatorColor: lime.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontFamily: bodyFont,
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
          color: states.contains(WidgetState.selected) ? lime : muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          size: 21,
          color: states.contains(WidgetState.selected) ? lime : muted,
        )),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panelRaised,
        labelStyle: const TextStyle(color: muted, fontSize: 13),
        hintStyle: const TextStyle(color: muted, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: controlBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: controlBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lime, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: onAccent,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w800, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: line),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: bodyFont, fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: lime),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: panelRaised,
        side: const BorderSide(color: line),
        labelStyle: const TextStyle(fontFamily: bodyFont, fontSize: 11, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: lime,
        textColor: ink,
        subtitleTextStyle: TextStyle(fontFamily: bodyFont, color: muted, fontSize: 12),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panelRaised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: panel,
        modalBackgroundColor: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: panelRaised,
        contentTextStyle: const TextStyle(fontFamily: bodyFont, color: ink),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: lime,
        selectionColor: lime.withValues(alpha: 0.22),
        selectionHandleColor: lime,
      ),
    );
  }
}
