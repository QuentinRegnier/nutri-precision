import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LiquidGlassColors {
  static const Color accentDark = Color(0xFF0A84FF);
  static const Color accentLight = Color(0xFF007AFF);
  static const Color destructiveDark = Color(0xFFFF453A);
  static const Color destructiveLight = Color(0xFFFF3B30);
  static const Color healthPink = Color(0xFFFF375F);
  static const Color warningAmber = Color(0xFFFF9F0A);

  static Color accent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? accentDark : accentLight;

  static Color destructive(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? destructiveDark : destructiveLight;

  static Color secondaryText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0x99EBEBF5)
          : const Color(0x993C3C43);

  static Color separator(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.black.withValues(alpha: 0.08);
}

class LiquidGlassTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: LiquidGlassColors.accentDark,
      onPrimary: Colors.white,
      primaryContainer: Color(0x330A84FF),
      onPrimaryContainer: Color(0xFFD6EAFF),
      secondary: Color(0xFF5AC8FA),
      onSecondary: Colors.black,
      secondaryContainer: Color(0x26FFFFFF),
      onSecondaryContainer: Colors.white,
      surface: Color(0xFF141418),
      onSurface: Colors.white,
      surfaceContainerHighest: Color(0xFF222228),
      onSurfaceVariant: Color(0x99EBEBF5),
      outline: Color(0x29FFFFFF),
      outlineVariant: Color(0x18FFFFFF),
      error: LiquidGlassColors.destructiveDark,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.black,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.white.withValues(alpha: 0.06),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: LiquidGlassColors.accentDark,
        scaffoldBackgroundColor: Colors.black,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
        ),
        iconTheme: IconThemeData(color: Colors.white, size: 22),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1A1A20).withValues(alpha: 0.78),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12), width: 0.8),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF1C1C22),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: const Color(0xFF16161C),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        dragHandleColor: Colors.white.withValues(alpha: 0.25),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.10),
        thickness: 0.5,
        space: 0.5,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: Color(0x7AEBEBF5)),
        labelStyle: const TextStyle(color: Color(0x99EBEBF5)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10), width: 0.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10), width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LiquidGlassColors.accentDark, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LiquidGlassColors.accentDark,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const StadiumBorder(),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: -0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.06),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const StadiumBorder(),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18), width: 0.9),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: LiquidGlassColors.accentDark,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.07),
        selectedColor: LiquidGlassColors.accentDark.withValues(alpha: 0.28),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w500),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? LiquidGlassColors.accentDark
                : Colors.white.withValues(alpha: 0.18)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF23232A),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
        ),
      ),
    );
  }

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: LiquidGlassColors.accentLight,
      onPrimary: Colors.white,
      primaryContainer: Color(0x22007AFF),
      onPrimaryContainer: Color(0xFF004799),
      secondary: Color(0xFF32ADE6),
      onSecondary: Colors.white,
      secondaryContainer: Color(0x14000000),
      onSecondaryContainer: Color(0xFF1C1C1E),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF1C1C1E),
      surfaceContainerHighest: Color(0xFFE5E5EA),
      onSurfaceVariant: Color(0x993C3C43),
      outline: Color(0x22000000),
      outlineVariant: Color(0x12000000),
      error: LiquidGlassColors.destructiveLight,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF2F2F7),
      splashFactory: NoSplash.splashFactory,
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: LiquidGlassColors.accentLight,
        scaffoldBackgroundColor: Color(0xFFF2F2F7),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          color: Color(0xFF1C1C1E),
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.35,
        ),
        iconTheme: IconThemeData(color: Color(0xFF1C1C1E), size: 22),
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.82),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.07), width: 0.8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.05),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LiquidGlassColors.accentLight, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LiquidGlassColors.accentLight,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          shape: const StadiumBorder(),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1C1C1E),
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.14), width: 0.9),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.black.withValues(alpha: 0.08),
        thickness: 0.5,
        space: 0.5,
      ),
    );
  }
}
