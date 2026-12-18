import 'package:flutter/material.dart';

abstract final class AppTheme {
  // H2HFITNESS monochrome identity: premium black, white and graphite.
  static const navy = Color(0xFF0D0E10);
  static const panel = Color(0xFF181A1D);
  static const panelRaised = Color(0xFF222429);
  static const lime = Color(0xFFF7F7F5); // Compatibility alias.
  static const orange = Color(0xFFF5A36C);
  static const white = Color(0xFFF7F7F5);
  static const muted = Color(0xFFA9AAAD);
  static const accentSoft = Color(0x25F5A36C);
  static const surfaceBorder = Color(0xFF303236);
  static const success = Color(0xFF88D6AD);
  static const warning = Color(0xFFF6BF75);
  static const danger = Color(0xFFFFA49D);
  static const radiusCard = 14.0;
  static const radiusControl = 10.0;
  static const pagePadding = 18.0;

  static ThemeData get dark {
    const monochrome = Color(0xFFF7F7F5);
    final scheme = ColorScheme.fromSeed(
      seedColor: monochrome,
      brightness: Brightness.dark,
      primary: monochrome,
      onPrimary: navy,
      secondary: orange,
      onSecondary: navy,
      surface: panel,
      onSurface: white,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        displayLarge: TextStyle(color: white, fontWeight: FontWeight.w800, letterSpacing: -1.4),
        displayMedium: TextStyle(color: white, fontWeight: FontWeight.w800, letterSpacing: -1.0),
        headlineLarge: TextStyle(color: white, fontWeight: FontWeight.w900, letterSpacing: -.8),
        headlineMedium: TextStyle(color: white, fontWeight: FontWeight.w800, letterSpacing: -.5),
        headlineSmall: TextStyle(color: white, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.5),
        titleLarge: TextStyle(color: white, fontSize: 18, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(color: white, fontSize: 15, fontWeight: FontWeight.w600),
        titleSmall: TextStyle(color: white, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: white, height: 1.45),
        bodyMedium: TextStyle(color: white, height: 1.4),
        bodySmall: TextStyle(color: muted, fontSize: 12, height: 1.4),
        labelLarge: TextStyle(color: white, fontWeight: FontWeight.w700),
        labelMedium: TextStyle(color: muted, fontWeight: FontWeight.w600),
        labelSmall: TextStyle(color: muted, fontWeight: FontWeight.w600),
      ),
      scaffoldBackgroundColor: navy,
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: surfaceBorder),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: white,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: white, fontSize: 17, fontWeight: FontWeight.w800,
          letterSpacing: .5,
        ),
        iconTheme: IconThemeData(color: white),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        modalBackgroundColor: panel,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: surfaceBorder),
        ),
        titleTextStyle: const TextStyle(
          color: white, fontSize: 19, fontWeight: FontWeight.w900,
        ),
        contentTextStyle: const TextStyle(color: muted, height: 1.45),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: muted,
        textColor: white,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        minVerticalPadding: 8,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: white,
        linearTrackColor: surfaceBorder,
        circularTrackColor: surfaceBorder,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: panel,
        indicatorColor: panelRaised,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? orange : muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((states) =>
          IconThemeData(color: states.contains(WidgetState.selected) ? orange : muted)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panelRaised,
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: surfaceBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: surfaceBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: white, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: white,
          foregroundColor: navy,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusControl)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: white, side: const BorderSide(color: surfaceBorder),
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusControl)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: panel,
        selectedColor: panelRaised,
        side: const BorderSide(color: surfaceBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: const TextStyle(color: white, fontSize: 12),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: white),
      ),
      dividerColor: surfaceBorder,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: panelRaised,
        contentTextStyle: const TextStyle(color: white, height: 1.35),
        actionTextColor: white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: surfaceBorder),
        ),
      ),
    );
  }
}
