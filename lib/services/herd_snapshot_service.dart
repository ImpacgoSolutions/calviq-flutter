// lib/services/herd_snapshot_service.dart
//
// Offline herd snapshot (ARCHITECTURE_AUDIT.md §3.1 / A1).
//
// Animal pickers page and search the herd on the server (30 at a time). Offline
// they fall back to the device cache — but paged responses only cover the pages
// already viewed, so a picker could not find most animals offline. This service
// keeps a COMPLETE copy of the active herd on the device:
//
//   • when online: after login, when the connection comes back, and at most
//     every [maxAge] otherwise;
//   • fetched in pages (200 per request, server-side cursor) — never one huge
//     response, and never treating one page as the whole herd;
//   • written only after every page arrived (a partial download never replaces
//     a complete older snapshot);
//   • stored under the cache keys the pickers' offline fallback already reads
//     (`/cows`, `/calves`, `/cows/adults`), per account (LocalDbService scopes
//     every cache key by account, so switching accounts never mixes herds).
//
// Online behaviour of the app is unchanged.
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'auth/api_client.dart';
import 'local_db_service.dart';

typedef RawFetch = Future<dynamic> Function(String url);
typedef CacheWrite = Future<void> Function(String key, dynamic data);
typedef CacheRead = Future<dynamic> Function(String key);

class HerdSnapshotService {
  HerdSnapshotService._();

  static const metaKey = 'meta:herd_snapshot';
  static const pageSize = 200;
  static const maxPages = 100; // 20,000 animals per list
  static const defaultMaxAge = Duration(hours: 6);

  static Future<HerdSnapshotResult?>? _inFlight;

  /// Refreshes the snapshot unless a complete one younger than [maxAge] exists.
  /// Never throws: failures keep the previous snapshot. Concurrent calls share one run.
  static Future<HerdSnapshotResult?> refreshIfStale({
    Duration maxAge = defaultMaxAge,
    bool force = false,
    RawFetch? fetch,
    CacheWrite? write,
    CacheRead? read,
    DateTime Function()? now,
  }) {
    return _inFlight ??= _run(
      maxAge: maxAge,
      force: force,
      fetch: fetch ?? ApiClient.getRaw,
      write: write ?? LocalDbService.cacheResponse,
      read: read ?? LocalDbService.getCachedResponse,
      now: now ?? DateTime.now,
    ).whenComplete(() => _inFlight = null);
  }

  static Future<HerdSnapshotResult?> _run({
    required Duration maxAge,
    required bool force,
    required RawFetch fetch,
    required CacheWrite write,
    required CacheRead read,
    required DateTime Function() now,
  }) async {
    try {
      if (!force) {
        final meta = await read(metaKey);
        final at = meta is Map ? DateTime.tryParse(meta['at']?.toString() ?? '') : null;
        if (at != null && now().difference(at) < maxAge) return null; // fresh enough
      }
      final cows = await _allPages(fetch, '/cows');
      final calves = await _allPages(fetch, '/calves');
      // Complete download only from here on.
      await write('/cows', cows);
      await write('/calves', calves);
      // same rule as GET /cows/adults (active, not a calf), for the dam pickers
      await write('/cows/adults', cows.where((c) => c['status']?.toString() != 'Calf').toList());
      await write(metaKey, {'at': now().toIso8601String(), 'cows': cows.length, 'calves': calves.length});
      return HerdSnapshotResult(cows.length, calves.length);
    } catch (e) {
      debugPrint('Herd snapshot not refreshed: $e');
      return null;
    }
  }

  /// Every page of a paged list, following next_cursor. Throws if a page fails
  /// or the server does not answer with the paged envelope.
  static Future<List<Map<String, dynamic>>> _allPages(RawFetch fetch, String endpoint) async {
    final out = <Map<String, dynamic>>[];
    String? cursor;
    for (var page = 0; page < maxPages; page++) {
      final c = cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}';
      final body = await fetch('$endpoint?limit=$pageSize&sort_by=tag_number&sort_order=asc$c');
      if (body is! Map || body['data'] is! List) throw StateError('unexpected response for $endpoint');
      out.addAll((body['data'] as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)));
      final p = body['pagination'];
      cursor = p is Map && p['has_more'] == true ? p['next_cursor']?.toString() : null;
      if (cursor == null || cursor.isEmpty) return out;
    }
    throw StateError('$endpoint: more than ${maxPages * pageSize} rows — snapshot not stored');
  }
}

class HerdSnapshotResult {
  const HerdSnapshotResult(this.cows, this.calves);
  final int cows;
  final int calves;
}
