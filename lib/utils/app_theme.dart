import 'package:flutter/material.dart';

class AppTheme {
  // ── Brand colours (shared) ──────────────────────────────────────────────
  static const Color _green = Color(0xFF166534);
  static const Color _greenLight = Color(0xFF22C55E);

  // ── Light palette ────────────────────────────────────────────────────────
  static const Color _lightBg = Color(0xFFF8FAFC);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightAppBar = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF1E293B);
  static const Color _lightTextSecondary = Color(0xFF64748B);
  static const Color _lightBorder = Color(0xFFE2E8F0);
  static const Color _lightInputFill = Color(0xFFFFFFFF);

  // ── Dark palette ─────────────────────────────────────────────────────────
  static const Color _darkBg = Color(0xFF0F172A); // Slate-900
  static const Color _darkSurface = Color(0xFF1E293B); // Slate-800
  static const Color _darkCard = Color(0xFF1E293B); // same as surface
  static const Color _darkAppBar = Color(0xFF1E293B);
  static const Color _darkTextPrimary = Color(0xFFF1F5F9); // Slate-100
  static const Color _darkTextSecondary = Color(0xFF94A3B8); // Slate-400
  static const Color _darkBorder = Color(0xFF334155); // Slate-700
  static const Color _darkInputFill = Color(0xFF334155);
  static const Color _darkDivider = Color(0xFF334155);

  // ── Light ThemeData ──────────────────────────────────────────────────────
  static ThemeData get light => ThemeData(
        brightness: Brightness.light,
        primaryColor: _green,
        scaffoldBackgroundColor: _lightBg,
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.light(
          primary: _green,
          secondary: _greenLight,
          surface: _lightSurface,
          onPrimary: Colors.white,
          onSurface: _lightTextPrimary,
          outline: _lightBorder,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _lightAppBar,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: _lightTextPrimary),
          titleTextStyle: TextStyle(
            color: _lightTextPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: 'Inter',
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: _lightSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: _lightBorder,
          thickness: 1,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? _green : Colors.white),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? _greenLight : const Color(0xFFCBD5E1)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _green,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _green),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _lightInputFill,
          labelStyle: const TextStyle(color: _lightTextSecondary),
          hintStyle: const TextStyle(color: _lightTextSecondary),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _lightBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _lightBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _green),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: _lightSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: _lightSurface,
          surfaceTintColor: Colors.transparent,
        ),
        listTileTheme: const ListTileThemeData(
          textColor: _lightTextPrimary,
          iconColor: _lightTextSecondary,
        ),
      );

  // ── Dark ThemeData ───────────────────────────────────────────────────────
  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        primaryColor: _green,
        scaffoldBackgroundColor: _darkBg,
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.dark(
          primary: _green,
          secondary: _greenLight,
          surface: _darkSurface,
          onPrimary: Colors.white,
          onSurface: _darkTextPrimary,
          outline: _darkBorder,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _darkAppBar,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: _darkTextPrimary),
          titleTextStyle: TextStyle(
            color: _darkTextPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: 'Inter',
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: _darkCard,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: _darkDivider,
          thickness: 1,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? _green : Colors.white),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? _greenLight : const Color(0xFF475569)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _green,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _greenLight),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _darkInputFill,
          labelStyle: const TextStyle(color: _darkTextSecondary),
          hintStyle: const TextStyle(color: _darkTextSecondary),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _darkBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _darkBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _green),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: _darkSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: _darkSurface,
          surfaceTintColor: Colors.transparent,
        ),
        listTileTheme: const ListTileThemeData(
          textColor: _darkTextPrimary,
          iconColor: _darkTextSecondary,
        ),
      );
}

// ── Theme-aware colour helpers ──────────────────────────────────────────────
extension AppColorsX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get bgColor =>
      isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

  Color get surfaceColor =>
      isDark ? const Color(0xFF1E293B) : Colors.white;

  Color get cardColor =>
      isDark ? const Color(0xFF1E293B) : Colors.white;

  Color get textPrimary =>
      isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B);

  Color get textSecondary =>
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  Color get borderColor =>
      isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

  Color get iconBoxColor =>
      isDark ? const Color(0xFF334155) : const Color(0xFFF5F5F4);

  Color get iconColor =>
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF57534E);

  Color get dividerColor =>
      isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

  Color get inputFillColor =>
      isDark ? const Color(0xFF334155) : Colors.white;

  // ── Semantic tinted backgrounds (adapt to dark mode) ─────────────────────
  Color get successBgColor =>
      isDark ? const Color(0xFF15803D).withValues(alpha: 0.15) : const Color(0xFFF0FDF4);
  Color get successBorderColor =>
      isDark ? const Color(0xFF15803D).withValues(alpha: 0.30) : const Color(0xFFDCFCE7);

  Color get errorBgColor =>
      isDark ? const Color(0xFFDC2626).withValues(alpha: 0.15) : const Color(0xFFFEF2F2);
  Color get errorBorderColor =>
      isDark ? const Color(0xFFDC2626).withValues(alpha: 0.30) : const Color(0xFFFECACA);

  Color get warningBgColor =>
      isDark ? const Color(0xFFD97706).withValues(alpha: 0.15) : const Color(0xFFFEF3C7);
  Color get warningBorderColor =>
      isDark ? const Color(0xFFD97706).withValues(alpha: 0.30) : const Color(0xFFFDE68A);

  Color get infoBgColor =>
      isDark ? const Color(0xFF2563EB).withValues(alpha: 0.15) : const Color(0xFFEFF6FF);
  Color get infoBorderColor =>
      isDark ? const Color(0xFF2563EB).withValues(alpha: 0.30) : const Color(0xFFBFDBFE);

  Color get purpleBgColor =>
      isDark ? const Color(0xFF7C3AED).withValues(alpha: 0.15) : const Color(0xFFF5F3FF);
  Color get purpleBorderColor =>
      isDark ? const Color(0xFF7C3AED).withValues(alpha: 0.30) : const Color(0xFFDDD6FE);

  Color get pinkBgColor =>
      isDark ? const Color(0xFFEC4899).withValues(alpha: 0.15) : const Color(0xFFFCE7F3);
  Color get pinkBorderColor =>
      isDark ? const Color(0xFFEC4899).withValues(alpha: 0.30) : const Color(0xFFFBCFE8);

  Color get skyBgColor =>
      isDark ? const Color(0xFF0284C7).withValues(alpha: 0.15) : const Color(0xFFF0F9FF);
  Color get skyBorderColor =>
      isDark ? const Color(0xFF0284C7).withValues(alpha: 0.30) : const Color(0xFFBAE6FD);

  Color get amberBgColor =>
      isDark ? const Color(0xFFEA580C).withValues(alpha: 0.15) : const Color(0xFFFFF7ED);
  Color get amberBorderColor =>
      isDark ? const Color(0xFFEA580C).withValues(alpha: 0.30) : const Color(0xFFFED7AA);

  Color get neutralBgColor =>
      isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9);
  Color get neutralBorderColor =>
      isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

  Color get mintBgColor =>
      isDark ? const Color(0xFF10B981).withValues(alpha: 0.15) : const Color(0xFFECFDF5);
}
