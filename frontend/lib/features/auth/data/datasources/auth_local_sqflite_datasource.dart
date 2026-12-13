import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/auth_user_entity.dart';
import '../models/auth_user_model.dart';
import '../models/registration_model.dart';

class QueuedRegistration {
  const QueuedRegistration({required this.id, required this.payload});

  final String id;
  final String payload;
}

abstract interface class AuthSecretStorage {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
}

class FlutterAuthSecretStorage implements AuthSecretStorage {
  FlutterAuthSecretStorage(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

abstract interface class AuthLocalDataSource {
  Future<void> cacheUser(AuthUserModel user);
  Future<AuthUserModel?> getCachedUser();
  Future<void> clearSession();
  Future<void> enqueueRegistration(RegistrationModel request);
  Future<List<QueuedRegistration>> getQueuedRegistrations();
  Future<void> removeQueuedRegistration(String id);
}

class AuthLocalSqfliteDataSource implements AuthLocalDataSource {
  AuthLocalSqfliteDataSource({
    FlutterSecureStorage secureStorage = const FlutterSecureStorage(),
    AuthSecretStorage? secretStorage,
    String? databasePath,
  })  : _secretStorage =
            secretStorage ?? FlutterAuthSecretStorage(secureStorage),
        _databasePath = databasePath;

  static const _queuePrefix = 'registration_queue_';
  static const _webSessionKey = 'saamep_auth_session_v1';
  static const _webQueueIndexKey = 'saamep_registration_queue_index_v1';
  final AuthSecretStorage _secretStorage;
  final String? _databasePath;
  Database? _openedDatabase;

  Future<Database> get _db async {
    if (_openedDatabase != null) return _openedDatabase!;
    final databasesPath = _databasePath ??
        path.join(
          await getDatabasesPath(),
          'saamep_auth.db',
        );
    _openedDatabase = await openDatabase(
      databasesPath,
      version: 9,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE auth_session (
            session_id INTEGER PRIMARY KEY CHECK (session_id = 1),
            user_id TEXT NOT NULL,
            username TEXT NOT NULL,
            full_name TEXT NOT NULL,
            role TEXT NOT NULL,
            status TEXT NOT NULL,
            school TEXT NOT NULL,
            must_change_password INTEGER NOT NULL,
            session_cache_minutes INTEGER NOT NULL DEFAULT 1440,
            specialization TEXT,
            relation TEXT,
            grade_section TEXT,
            gender TEXT,
            preferred_language TEXT NOT NULL DEFAULT 'en',
            parent_id_code TEXT,
            cached_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE registration_queue (
            id TEXT PRIMARY KEY,
            state TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE parent_student_links (
            id TEXT PRIMARY KEY NOT NULL,
            parent_user_id TEXT NOT NULL,
            student_user_id TEXT,
            student_username TEXT NOT NULL,
            parent_id_code TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending' COLLATE NOCASE
              CHECK (status IN ('pending', 'approved')),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
          )
        ''');
        await db.execute('''
          CREATE UNIQUE INDEX IF NOT EXISTS idx_parent_student_request
          ON parent_student_links(parent_user_id, lower(student_username))
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE registration_queue (
              id TEXT PRIMARY KEY,
              state TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN session_cache_minutes INTEGER NOT NULL DEFAULT 1440',
          );
        }
        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN specialization TEXT',
          );
        }
        if (oldVersion < 5) {
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN relation TEXT',
          );
        }
        if (oldVersion < 6) {
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN grade_section TEXT',
          );
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN gender TEXT',
          );
        }
        if (oldVersion < 7) {
          await db.execute(
            "ALTER TABLE auth_session ADD COLUMN preferred_language TEXT NOT NULL DEFAULT 'en'",
          );
        }
        if (oldVersion < 8) {
          await db.execute(
            'ALTER TABLE auth_session ADD COLUMN parent_id_code TEXT',
          );
        }
        if (oldVersion < 9) {
          await db.execute('''
            CREATE TABLE parent_student_links (
              id TEXT PRIMARY KEY NOT NULL,
              parent_user_id TEXT NOT NULL,
              student_user_id TEXT,
              student_username TEXT NOT NULL,
              parent_id_code TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'pending' COLLATE NOCASE
                CHECK (status IN ('pending', 'approved')),
              created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            )
          ''');
          await db.execute('''
            CREATE UNIQUE INDEX IF NOT EXISTS idx_parent_student_request
            ON parent_student_links(parent_user_id, lower(student_username))
          ''');
        }
      },
    );
    return _openedDatabase!;
  }

  Future<void> close() async {
    await _openedDatabase?.close();
    _openedDatabase = null;
  }

  @override
  Future<void> cacheUser(AuthUserModel user) async {
    if (user.status != AccountStatus.active) {
      throw StateError('Only Active users may be cached as a session.');
    }
    if (kIsWeb) {
      await _secretStorage.write(
        key: _webSessionKey,
        value: jsonEncode(user.toMap()),
      );
      return;
    }
    final db = await _db;
    await db.insert(
      'auth_session',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<AuthUserModel?> getCachedUser() async {
    if (kIsWeb) {
      final raw = await _secretStorage.read(key: _webSessionKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid cached authentication session.');
      }
      final map = Map<String, Object?>.from(decoded);
      final timestamp = map['cached_at'];
      if (timestamp is! String) {
        throw const FormatException(
            'Cached authentication timestamp is missing.');
      }
      final cachedAt = DateTime.tryParse(timestamp);
      final user = AuthUserModel.fromMap(map);
      if (cachedAt == null ||
          DateTime.now().toUtc().difference(cachedAt) >
              Duration(minutes: user.sessionCacheMinutes)) {
        await clearSession();
        return null;
      }
      return user.status == AccountStatus.active ? user : null;
    }
    final db = await _db;
    final rows = await db.query(
      'auth_session',
      where: 'session_id = 1',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final cachedAt = DateTime.tryParse(rows.first['cached_at']! as String);
    final user = AuthUserModel.fromMap(rows.first);
    if (cachedAt == null ||
        DateTime.now().toUtc().difference(cachedAt) >
            Duration(minutes: user.sessionCacheMinutes)) {
      await clearSession();
      return null;
    }
    if (user.status != AccountStatus.active) return null;
    return user;
  }

  @override
  Future<void> clearSession() async {
    if (kIsWeb) {
      await _secretStorage.delete(key: _webSessionKey);
      return;
    }
    final db = await _db;
    await db.delete('auth_session');
  }

  @override
  Future<void> enqueueRegistration(RegistrationModel request) async {
    final id = request.requestId.isNotEmpty
        ? request.requestId
        : DateTime.now().microsecondsSinceEpoch.toString();
    final key = '$_queuePrefix$id';
    if (kIsWeb) {
      final ids = await _readWebQueueIds();
      await _secretStorage.write(
        key: key,
        value: request.toSecurePayload(),
      );
      if (!ids.contains(id)) {
        ids.add(id);
        await _writeWebQueueIds(ids);
      }
      return;
    }
    final db = await _db;
    await db.insert('registration_queue', {
      'id': id,
      'state': 'queued',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    try {
      await _secretStorage.write(
        key: key,
        value: request.toSecurePayload(),
      );
    } on PlatformException {
      await db.delete(
        'registration_queue',
        where: 'id = ?',
        whereArgs: [id],
      );
      rethrow;
    }
  }

  @override
  Future<List<QueuedRegistration>> getQueuedRegistrations() async {
    if (kIsWeb) {
      final ids = await _readWebQueueIds();
      final registrations = <QueuedRegistration>[];
      var indexChanged = false;
      for (final id in ids.toList()) {
        final payload = await _secretStorage.read(key: '$_queuePrefix$id');
        if (payload == null) {
          ids.remove(id);
          indexChanged = true;
          continue;
        }
        RegistrationModel.fromSecurePayload(payload);
        registrations.add(QueuedRegistration(id: id, payload: payload));
      }
      if (indexChanged) await _writeWebQueueIds(ids);
      return registrations;
    }
    final db = await _db;
    final rows = await db.query(
      'registration_queue',
      where: 'state = ?',
      whereArgs: const ['queued'],
      orderBy: 'created_at ASC',
    );
    final registrations = <QueuedRegistration>[];
    for (final row in rows) {
      final id = row['id']! as String;
      final payload = await _secretStorage.read(key: '$_queuePrefix$id');
      if (payload == null) {
        await removeQueuedRegistration(id);
        continue;
      }
      // Validate the encrypted payload before attempting synchronization.
      RegistrationModel.fromSecurePayload(payload);
      registrations.add(QueuedRegistration(id: id, payload: payload));
    }
    return registrations;
  }

  @override
  Future<void> removeQueuedRegistration(String id) async {
    if (kIsWeb) {
      await _secretStorage.delete(key: '$_queuePrefix$id');
      final ids = await _readWebQueueIds();
      ids.remove(id);
      await _writeWebQueueIds(ids);
      return;
    }
    final db = await _db;
    await _secretStorage.delete(key: '$_queuePrefix$id');
    await db.delete('registration_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<String>> _readWebQueueIds() async {
    final raw = await _secretStorage.read(key: _webQueueIndexKey);
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic> || decoded.any((value) => value is! String)) {
      throw const FormatException('Invalid offline registration queue index.');
    }
    return decoded.cast<String>();
  }

  Future<void> _writeWebQueueIds(List<String> ids) async {
    if (ids.isEmpty) {
      await _secretStorage.delete(key: _webQueueIndexKey);
      return;
    }
    await _secretStorage.write(
      key: _webQueueIndexKey,
      value: jsonEncode(ids),
    );
  }
}
