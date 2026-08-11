import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class LocalDbService {
  static Database? _db;

  static Future<Database> get _database async {
    _db ??= await _open();
    return _db!;
  }

  static Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'dfms_offline.db'),
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pending_sync (
            id        INTEGER PRIMARY KEY AUTOINCREMENT,
            method    TEXT    NOT NULL,
            endpoint  TEXT    NOT NULL,
            payload   TEXT,
            created_at INTEGER NOT NULL,
            retry_count INTEGER DEFAULT 0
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
      String method, String endpoint, dynamic payload) async {
    if (kIsWeb) return 0;
    final db = await _database;
    return db.insert('pending_sync', {
      'method': method,
      'endpoint': endpoint,
      'payload': payload != null ? jsonEncode(payload) : null,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'retry_count': 0,
    });
  }

  static Future<List<Map<String, dynamic>>> getPendingOps() async {
    if (kIsWeb) return [];
    final db = await _database;
    return db.query('pending_sync', orderBy: 'id ASC');
  }

  static Future<void> deleteOp(int id) async {
    if (kIsWeb) return;
    final db = await _database;
    await db.delete('pending_sync', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> incrementRetry(int id) async {
    if (kIsWeb) return;
    final db = await _database;
    await db.rawUpdate(
        'UPDATE pending_sync SET retry_count = retry_count + 1 WHERE id = ?',
        [id]);
  }

  static Future<int> getPendingCount() async {
    if (kIsWeb) return 0;
    final db = await _database;
    final rows =
        await db.rawQuery('SELECT COUNT(*) as c FROM pending_sync');
    return (rows.first['c'] as int?) ?? 0;
  }

  // ── Response cache ──────────────────────────────────────────────────────────

  static Future<void> cacheResponse(String key, dynamic data) async {
    if (kIsWeb) return;
    try {
      final db = await _database;
      await db.insert(
        'response_cache',
        {
          'cache_key': key,
          'data': jsonEncode(data),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  static Future<dynamic> getCachedResponse(String key) async {
    if (kIsWeb) return null;
    try {
      final db = await _database;
      final rows = await db.query('response_cache',
          where: 'cache_key = ?', whereArgs: [key]);
      if (rows.isEmpty) return null;
      return jsonDecode(rows.first['data'] as String);
    } catch (_) {
      return null;
    }
  }

  static Future<void> invalidateCacheByPrefix(String prefix) async {
    if (kIsWeb) return;
    try {
      final db = await _database;
      await db.delete('response_cache',
          where: 'cache_key LIKE ?', whereArgs: ['$prefix%']);
    } catch (_) {}
  }

  // ── Blocks cache ────────────────────────────────────────────────────────────

  static Future<void> saveBlocks(List<dynamic> blocks) async {
    if (kIsWeb) return;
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
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getCachedBlocks() async {
    if (kIsWeb) return [];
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
    if (kIsWeb) return 0;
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
    if (kIsWeb) return [];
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
    if (kIsWeb) return;
    try {
      final db = await _database;
      await db.update(
        'photos',
        {'uploaded': 1, 'server_url': serverUrl},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (_) {}
  }

  static Future<void> deletePhoto(int id) async {
    if (kIsWeb) return;
    try {
      final db = await _database;
      await db.delete('photos', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static Future<void> close() async {
    if (kIsWeb) return;
    await _db?.close();
    _db = null;
  }
}
