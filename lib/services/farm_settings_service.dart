import 'auth/api_client.dart';

/// Represents a single milking session configured for this farm.
class MilkingSession {
  final String id;      // 'morning' | 'midday' | 'evening'
  final String label;   // 'Morning' | 'Midday' | 'Evening'

  const MilkingSession(this.id, this.label);
}

/// All possible sessions in correct order.
const _allSessions = [
  MilkingSession('morning', 'Morning'),
  MilkingSession('midday',  'Midday'),
  MilkingSession('evening', 'Evening'),
];

class FarmSettingsService {
  // In-memory cache so we don't re-fetch on every milk entry open.
  static List<MilkingSession>? _cachedSessions;

  /// Returns the milking sessions configured for this farm.
  /// Falls back to [morning, evening] if fetch fails.
  static Future<List<MilkingSession>> getMilkingSessions() async {
    if (_cachedSessions != null) return _cachedSessions!;
    try {
      final r = await ApiClient.get('/milk/milking-sessions');
      if (r is Map) {
        final raw = r['milking_sessions'];
        if (raw is List && raw.isNotEmpty) {
          final ids = raw.map((e) => e.toString().toLowerCase()).toSet();
          final sessions = _allSessions.where((s) => ids.contains(s.id)).toList();
          if (sessions.isNotEmpty) {
            _cachedSessions = sessions;
            return _cachedSessions!;
          }
        }
      }
    } catch (_) {}
    // Default: 2x (morning + evening)
    _cachedSessions = [_allSessions[0], _allSessions[2]];
    return _cachedSessions!;
  }

  /// Saves milking sessions to server and invalidates cache.
  static Future<bool> saveMilkingSessions(List<String> sessionIds) async {
    try {
      final r = await ApiClient.put('/milk/milking-sessions', {
        'milking_sessions': sessionIds,
      });
      if (r is Map && r['success'] == true) {
        _cachedSessions = null; // invalidate — next fetch will be fresh
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Force-invalidate cache (call after changing settings).
  static void invalidateCache() => _cachedSessions = null;
}
