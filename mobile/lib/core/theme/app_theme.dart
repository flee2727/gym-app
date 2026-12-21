import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const navy = Color(0xFF0B1220);
  static const panel = Color(0xFF121B29);
  static const panelRaised = Color(0xFF162235);
  static const line = Color(0xFF223147);
  static const lime = Color(0xFFC8FF3D);
  static const blue = Color(0xFF5B8CFF);
  static const mint = Color(0xFF7CFFB2);
  static const muted = Color(0xFF8D9AAB);
  static const ink = Color(0xFFF4F7F2);

  static const white = ink;
  static const surfaceBorder = line;
  static const accentSoft = Color(0xFF304222);
  static const orange = Color(0xFFFF7518);
  static const danger = Color(0xFFFF626C);
  static const warning = Color(0xFFFFBC67);
  static const success = mint;
  static const radiusCard = 18.0;
  static const radiusControl = 12.0;

  static const displayFont = 'BricolageGrotesque';
  static const bodyFont = 'Manrope';

  static ThemeData get dark {
    final baseText = ThemeData.dark().textTheme.apply(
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
      seedColor: lime,
      brightness: Brightness.dark,
      primary: lime,
      onPrimary: navy,
      secondary: blue,
      onSecondary: Colors.white,
      surface: panel,
      onSurface: ink,
      error: const Color(0xFFFF6B75),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: bodyFont,
      textTheme: textTheme,
      scaffoldBackgroundColor: navy,
      canvasColor: navy,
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
        backgroundColor: navy,
        foregroundColor: ink,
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
        hintStyle: TextStyle(color: muted.withValues(alpha: 0.75), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF2A3A52)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF2A3A52)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lime, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: navy,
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
