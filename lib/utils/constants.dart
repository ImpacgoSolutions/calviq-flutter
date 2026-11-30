// lib/utils/constants.dart
import 'package:flutter/material.dart';
 
/// --------------------------------------------------------------------------
/// APP COLORS
/// --------------------------------------------------------------------------
class AppColors {
  static const Color primary = Color(0xFF166534);
  static const Color primaryLight = Color(0xFF22C55E);
  static const Color background = Color(0xFFF8FAFC);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
 
  /// Alert Colors
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningBorder = Color(0xFFFDE68A);
  static const Color warningText = Color(0xFF92400E);
  static const Color warningIcon = Color(0xFFD97706);
 
  static const Color infoBg = Color(0xFFE0F2FE);
  static const Color infoBorder = Color(0xFFBAE6FD);
  static const Color infoText = Color(0xFF0C4A6E);
  static const Color infoIcon = Color(0xFF0284C7);
 
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successBorder = Color(0xFFBBF7D0);
  static const Color successText = Color(0xFF14532D);
  static const Color successIcon = Color(0xFF16A34A);
 
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color errorBorder = Color(0xFFFECACA);
  static const Color errorText = Color(0xFF7F1D1D);
  static const Color errorIcon = Color(0xFFDC2626);
 
  /// Status Colors
  static const Color lactatingBg = Color(0xFFDCFCE7);
  static const Color lactatingText = Color(0xFF166534);
 
  static const Color pregnantBg = Color(0xFFDBEAFE);
  static const Color pregnantText = Color(0xFF1E40AF);
 
  static const Color dryBg = Color(0xFFF5F5F4);
  static const Color dryText = Color(0xFF57534E);
 
  static const Color calfBg = Color(0xFFFEF3C7);
  static const Color calfText = Color(0xFF92400E);
}
/// --------------------------------------------------------------------------
/// API CONFIGURATION
/// --------------------------------------------------------------------------
class ApiConstants {
  /// Environment name, set at build time:
  ///   flutter run --dart-define-from-file=env/test.json
  /// Defaults to production when nothing is passed (release builds unchanged).
  static const String appEnv =
      String.fromEnvironment('APP_ENV', defaultValue: 'production');
  static bool get isProduction => appEnv == 'production';

  /// Base URL — comes from API_BASE_URL in the env file; production by default.
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.dfms.impacgo.com/api',
  );
  static String get baseUrl => _baseUrl;
 
  /// ── Endpoints (relative path only — always combined with baseUrl) ────────
  static const String login = "/login";
  static const String admin = "/admin";
  static const String users = "/users";
  static const String cows = "/cows";
  static const String calves = "/calves"; // ← ADDED
  static const String blocks = "/blocks";
  static const String treatments = "/treatments";
  static const String vaccinations = "/vaccinations";
  static const String staff = "/staff";
  static const String farmSettings = "/farm-settings";
  static const String inventory = "/inventory";
  static const String reports = "/reports";
  static const String calfHealthRecords = '/calf-health-records';
}
 
 