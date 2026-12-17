import 'package:flutter/material.dart';

abstract final class AppTheme {
  // H2HFITNESS monochrome identity: premium black, white and graphite.
  static const navy = Color(0xFF080808);
  static const panel = Color(0xFF171717);
  static const panelRaised = Color(0xFF242424);
  static const lime = Color(0xFFFFFFFF); // Compatibility alias.
  static const orange = Color(0xFFFFFFFF); // Compatibility alias.
  static const white = Color(0xFFF7F7F7);
  static const muted = Color(0xFFAAAAAA);
  static const accentSoft = Color(0x26FFFFFF);
  static const surfaceBorder = Color(0xFF3B3B3B);
  static const success = Color(0xFFBDBDBD);
  static const warning = Color(0xFF929292);
  static const danger = Color(0xFFE0E0E0);
  static const radiusCard = 22.0;
  static const radiusControl = 16.0;
  static const pagePadding = 18.0;

  static ThemeData get dark {
    const monochrome = Color(0xFFF7F7F7);
    final scheme = ColorScheme.fromSeed(
      seedColor: monochrome,
      brightness: Brightness.dark,
      primary: monochrome,
      onPrimary: navy,
      secondary: const Color(0xFFBDBDBD),
      onSecondary: navy,
      surface: panel,
      onSurface: white,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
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
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: panel,
        indicatorColor: accentSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? white : muted,
        )),
        iconTheme: WidgetStateProperty.resolveWith((states) =>
          IconThemeData(color: states.contains(WidgetState.selected) ? white : muted)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panelRaised,
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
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
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusControl)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: white),
      ),
      dividerColor: surfaceBorder,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: panelRaised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
