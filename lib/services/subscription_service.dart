import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionService {
  static const String _planTypeKey = 'plan_type';
  static const String _trialExpiryKey = 'trial_expiry';
  static const String _isExpiredKey = 'is_trial_expired';

  /// Save subscription data after login
  static Future<void> save({
    required String planType,
    required String trialExpiry,
    required bool isExpired,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_planTypeKey, planType);
    await prefs.setString(_trialExpiryKey, trialExpiry);
    await prefs.setBool(_isExpiredKey, isExpired);
  }

  /// Check if subscription is expired
  static Future<bool> isExpired() async {
    final prefs = await SharedPreferences.getInstance();
    final isExpiredFlag = prefs.getBool(_isExpiredKey) ?? false;
    if (isExpiredFlag) return true;

    final trialExpiryStr = prefs.getString(_trialExpiryKey);
    if (trialExpiryStr == null || trialExpiryStr.isEmpty) return false;

    try {
      final expiry = DateTime.parse(trialExpiryStr);
      return DateTime.now().isAfter(expiry);
    } catch (_) {
      return false;
    }
  }

  /// Get plan type
  static Future<String> getPlanType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_planTypeKey) ?? 'trial';
  }

  /// Clear subscription data on logout
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_planTypeKey);
    await prefs.remove(_trialExpiryKey);
    await prefs.remove(_isExpiredKey);
  }
}
