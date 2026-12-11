import 'package:flutter/material.dart';

abstract final class MeshColors {
  static const background = Color(0xFF0B1719);
  static const panel = Color(0xFF122326);
  static const raised = Color(0xFF1A3033);
  static const line = Color(0xFF294145);
  static const accent = Color(0xFF67E3C4);
  static const text = Color(0xFFE8F2F0);
  static const muted = Color(0xFF97AEAD);
  static const tertiary = Color(0xFFF1B76B);
  static Color forSlot(int index) => switch (index) {
    0 => accent,
    1 => secondary,
    _ => tertiary,
  };
  static const secondary = Color(0xFF9CAFFA);
}

ThemeData meshTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: MeshColors.accent,
        brightness: Brightness.dark,
      ).copyWith(
        primary: MeshColors.accent,
        onPrimary: MeshColors.background,
        secondary: MeshColors.secondary,
        surface: MeshColors.panel,
        onSurface: MeshColors.text,
        onSurfaceVariant: MeshColors.muted,
        outlineVariant: MeshColors.line,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: MeshColors.background,
    dividerColor: MeshColors.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: MeshColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    textTheme: ThemeData.dark().textTheme.apply(
      bodyColor: MeshColors.text,
      displayColor: MeshColors.text,
    ),
    cardTheme: CardThemeData(
      color: MeshColors.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: MeshColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MeshColors.panel,
      hintStyle: const TextStyle(color: MeshColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: MeshColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: MeshColors.line),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: MeshColors.panel,
      indicatorColor: MeshColors.raised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: MeshColors.background,
      showDragHandle: true,
      modalBarrierColor: Colors.black54,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}
