import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint, visibleForTesting;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalDbService {
  static Database? _db;

  // No SQLite on web; widget tests can switch the local store off the same way.
  @visibleForTesting
  static bool disabledForTesting = false;
  static bool get _off => kIsWeb || disabledForTesting;

  // ── Account scope ──────────────────────────────────────────────────────────
  // Offline data belongs to one farm + user. Cache keys and queued writes are
  // tagged with "<admin_id>:<user_id>" (stored at login) so another account on
  // the same device never sees or sends them.
  static String? _scopeOverride; // tests
  @visibleForTesting
  static set scopeForTesting(String? s) => _scopeOverride = s;

  static Future<String> accountScope() async {
    if (_scopeOverride != null) return _scopeOverride!;
    try {
      final prefs = await SharedPreferences.getInstance();
      return '${prefs.getString('admin_id') ?? ''}:${prefs.getString('logged_in_user_id') ?? ''}';
    } catch (_) {
      return ':';
    }
  }

  static Future<Database> get _database async {
    _db ??= await _open();
    return _db!;
  }

  static Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'dfms_offline.db'),
      version: 5,
      onCreate: (db, version) async {
        // status: 'pending' (will be sent) | 'failed' (rejected by the server;
        // kept until the user retries or discards it — never deleted silently)
        await db.execute('''
          CREATE TABLE pending_sync (
            id        INTEGER PRIMARY KEY AUTOINCREMENT,
            method    TEXT    NOT NULL,
            endpoint  TEXT    NOT NULL,
            payload   TEXT,
            created_at INTEGER NOT NULL,
            retry_count INTEGER DEFAULT 0,
            owner     TEXT,
            status    TEXT    DEFAULT 'pending',
            last_error TEXT,
            idem_key  TEXT,
            last_attempt_at INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE response_cache (
            cache_key  TEXT PRIMARY KEY,
            data       TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE blocks (
            id             TEXT PRIMARY KEY,
            block_name     TEXT NOT NULL,
            description    TEXT,
            is_active      INTEGER DEFAULT 1,
            created_at     TEXT,
            block_type     TEXT DEFAULT 'General',
            capacity       INTEGER DEFAULT 0,
            initial_status TEXT DEFAULT 'available',
            admin_id       TEXT,
            animal_count   INTEGER DEFAULT 0,
            updated_at     INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE photos (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            record_type  TEXT NOT NULL,
            record_id    TEXT NOT NULL,
            local_path   TEXT NOT NULL,
            server_url   TEXT,
            created_at   INTEGER NOT NULL,
            uploaded     INTEGER DEFAULT 0
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS blocks (
              id             TEXT PRIMARY KEY,
              block_name     TEXT NOT NULL,
              description    TEXT,
              is_active      INTEGER DEFAULT 1,
              created_at     TEXT,
              block_type     TEXT DEFAULT 'General',
              capacity       INTEGER DEFAULT 0,
              initial_status TEXT DEFAULT 'available',
              admin_id       TEXT,
              animal_count   INTEGER DEFAULT 0,
              updated_at     INTEGER NOT NULL
            )
          ''');
        }
        if (oldVersion < 4) {
          // queued offline writes remember which farm + user made them
          try {
            await db.execute('ALTER TABLE pending_sync ADD COLUMN owner TEXT');
          } catch (_) {}
        }
        if (oldVersion < 5) {
          // failed writes are kept (status) with their reason; idempotency key per write
          for (final col in [
            "status TEXT DEFAULT 'pending'",
            'last_error TEXT',
            'idem_key TEXT',
            'last_attempt_at INTEGER',
          ]) {
            try {
              await db.execute('ALTER TABLE pending_sync ADD COLUMN $col');
            } catch (_) {}
          }
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS photos (
              id           INTEGER PRIMARY KEY AUTOINCREMENT,
              record_type  TEXT NOT NULL,
              record_id    TEXT NOT NULL,
              local_path   TEXT NOT NULL,
              server_url   TEXT,
              created_at   INTEGER NOT NULL,
              uploaded     INTEGER DEFAULT 0
            )
          ''');
        }
      },
    );
  }

  // ── Pending sync queue ──────────────────────────────────────────────────────

  static Future<int> enqueue(
      String method, String endpoint, dynamic payload, {String? idemKey}) async {
    if (_off) return 0;
    final db = await _database;
    return db.insert('pending_sync', {
      'method': method,
      'endpoint': endpoint,
      'payload': payload != null ? jsonEncode(payload) : null,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'retry_count': 0,
      'owner': await accountScope(),
      'status': 'pending',
      'idem_key': idemKey,
    });
  }

  /// Every queued write of the logged-in account (pending and failed), oldest first.
  static Future<List<Map<String, dynamic>>> getAllOps() async {
    if (_off) return [];
    final db = await _database;
    return db.query('pending_sync',
        where: 'owner = ? OR owner IS NULL', whereArgs: [await accountScope()], orderBy: 'id ASC');
  }

  /// Rejected by the server: kept with the reason, not sent again automatically.
  static Future<void> markFailed(int id, String error) async {
    if (_off) return;
    final db = await _database;
    await db.update('pending_sync',
        {'status': 'failed', 'last_error': error, 'last_attempt_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?', whereArgs: [id]);
  }

  /// A temporary problem (server error, busy): stays pending, retried later.
  static Future<void> recordAttempt(int id, String error) async {
    if (_off) return;
    final db = await _database;
    await db.rawUpdate(
        'UPDATE pending_sync SET retry_count = retry_count + 1, last_error = ?, last_attempt_at = ? WHERE id = ?',
        [error, DateTime.now().millisecondsSinceEpoch, id]);
  }

  static Future<void> setIdemKey(int id, String key) async {
    if (_off) return;
    final db = await _database;
    await db.update('pending_sync', {'idem_key': key}, where: 'id = ?', whereArgs: [id]);
  }

  /// User chose "Retry": back to pending with a NEW idempotency key (the server
  /// stored its rejection under the old key, and a rejected write changed nothing).
  static Future<void> resetForRetry(int id, String newKey) async {
    if (_off) return;
    final db = await _database;
    await db.update('pending_sync',
        {'status': 'pending', 'retry_count': 0, 'last_error': null, 'idem_key': newKey},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<int> getFailedCount() async {
    if (_off) return 0;
    final db = await _database;
    final rows = await db.rawQuery(
        "SELECT COUNT(*) as c FROM pending_sync WHERE (owner = ? OR owner IS NULL) AND status = 'failed'",
        [await accountScope()]);
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Queued writes of the logged-in account only. Another account's writes
  /// stay queued (not sent, not deleted) until that account logs in again.
  /// Writes queued before owners were recorded (app update) are assigned to
  /// the account that is logged in when they are first flushed — the same
  /// account that was using the app when they were queued.
  static Future<List<Map<String, dynamic>>> getPendingOps() async {
    if (_off) return [];
    final db = await _database;
    final owner = await accountScope();
    await db.rawUpdate('UPDATE pending_sync SET owner = ? WHERE owner IS NULL', [owner]);
    return db.query('pending_sync',
        where: "owner = ? AND (status IS NULL OR status = 'pending')", whereArgs: [owner], orderBy: 'id ASC');
  }

  static Future<void> deleteOp(int id) async {
    if (_off) return;
    final db = await _database;
    await db.delete('pending_sync', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> incrementRetry(int id) async {
    if (_off) return;
    final db = await _database;
    await db.rawUpdate(
        'UPDATE pending_sync SET retry_count = retry_count + 1 WHERE id = ?',
        [id]);
  }

  static Future<int> getPendingCount() async {
    if (_off) return 0;
    final db = await _database;
    final rows = await db.rawQuery(
        "SELECT COUNT(*) as c FROM pending_sync WHERE (owner = ? OR owner IS NULL) AND (status IS NULL OR status = 'pending')",
        [await accountScope()]);
    return (rows.first['c'] as int?) ?? 0;
  }

  // ── Response cache ──────────────────────────────────────────────────────────

  static Future<void> cacheResponse(String key, dynamic data) async {
    if (_off) return;
    try {
      final db = await _database;
      await db.insert(
        'response_cache',
        {
          'cache_key': '${await accountScope()}|$key',
          'data': jsonEncode(data),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  static Future<dynamic> getCachedResponse(String key) async {
    if (_off) return null;
    try {
      final db = await _database;
      final rows = await db.query('response_cache',
          where: 'cache_key = ?', whereArgs: ['${await accountScope()}|$key']);
      if (rows.isEmpty) return null;
      return jsonDecode(rows.first['data'] as String);
    } catch (_) {
      return null;
    }
  }

  static Future<void> invalidateCacheByPrefix(String prefix) async {
    if (_off) return;
    try {
      final db = await _database;
      final scope = await accountScope();
      // plain (ApiClient.get) and raw: (ApiClient.getRaw, paged lists) entries
      await db.delete('response_cache',
          where: 'cache_key LIKE ? OR cache_key LIKE ?',
          whereArgs: ['$scope|$prefix%', '$scope|raw:$prefix%']);
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  // ── Blocks cache ────────────────────────────────────────────────────────────

  static Future<void> saveBlocks(List<dynamic> blocks) async {
    if (_off) return;
    try {
      final db = await _database;
      final batch = db.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final b in blocks) {
        if (b is! Map) continue;
        batch.insert(
          'blocks',
          {
            'id': b['id']?.toString() ?? '',
            'block_name': b['block_name']?.toString() ?? '',
            'description': b['description']?.toString(),
            'is_active': (b['is_active'] == true || b['is_active'] == 1) ? 1 : 0,
            'created_at': b['created_at']?.toString(),
            'block_type': b['block_type']?.toString() ?? 'General',
            'capacity': _toInt(b['capacity']),
            'initial_status': b['initial_status']?.toString() ?? 'available',
            'admin_id': b['admin_id']?.toString(),
            'animal_count': _toInt(b['animal_count']),
            'updated_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  /// Logout: remove cached farm data (responses, blocks) so the next account
  /// on this device can never see it. Queued offline writes are kept — they
  /// are owner-tagged and only sent when their own account logs in again.
  static Future<void> clearAccountCache() async {
    if (_off) return;
    try {
      final db = await _database;
      await db.delete('response_cache');
      await db.delete('blocks');
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getCachedBlocks() async {
    if (_off) return [];
    try {
      final db = await _database;
      return await db.query('blocks', orderBy: 'block_name ASC');
    } catch (_) {
      return [];
    }
  }

  // ── Photos ──────────────────────────────────────────────────────────────────

  static Future<int> savePhoto({
    required String recordType,
    required String recordId,
    required String localPath,
  }) async {
    if (_off) return 0;
    try {
      final db = await _database;
      return await db.insert('photos', {
        'record_type': recordType,
        'record_id': recordId,
        'local_path': localPath,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'uploaded': 0,
      });
    } catch (_) {
      return 0;
    }
  }

  static Future<List<Map<String, dynamic>>> getPhotos(
      String recordType, String recordId) async {
    if (_off) return [];
    try {
      final db = await _database;
      return await db.query(
        'photos',
        where: 'record_type = ? AND record_id = ?',
        whereArgs: [recordType, recordId],
        orderBy: 'created_at DESC',
      );
    } catch (_) {
      return [];
    }
  }

  static Future<void> markPhotoUploaded(int id, String serverUrl) async {
    if (_off) return;
    try {
      final db = await _database;
      await db.update(
        'photos',
        {'uploaded': 1, 'server_url': serverUrl},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  static Future<void> deletePhoto(int id) async {
    if (_off) return;
    try {
      final db = await _database;
      await db.delete('photos', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('LocalDB error: $e');
    }
  }

  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static Future<void> close() async {
    if (_off) return;
    await _db?.close();
    _db = null;
  }
}
