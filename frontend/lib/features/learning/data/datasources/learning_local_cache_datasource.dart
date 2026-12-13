import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'package:saamep_frontend/core/persistence/local_binary_storage.dart';

abstract interface class LearningLocalCacheDataSource {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> clearPrivateData();
  Future<List<int>?> readPdf(String path);
  Future<void> writePdf(String path, List<int> bytes);
  Future<void> deletePdf(String path);
}

class LearningLocalSqliteCacheDataSource
    implements LearningLocalCacheDataSource {
  LearningLocalSqliteCacheDataSource({
    FlutterSecureStorage secureStorage = const FlutterSecureStorage(),
    String? databasePath,
  })  : _secureStorage = secureStorage,
        _databasePath = databasePath;

  static const _webPrefix = 'saamep_learning_cache_';
  static const _pdfStoragePrefix = 'learning-pdf:';
  static const _maxCachedPdfBytes = 100 * 1024 * 1024;
  final FlutterSecureStorage _secureStorage;
  final String? _databasePath;
  Database? _openedDatabase;

  Future<Database> get _db async {
    if (_openedDatabase != null) return _openedDatabase!;
    final location = _databasePath ??
        path.join(await getDatabasesPath(), 'saamep_learning_cache.db');
    _openedDatabase = await openDatabase(
      location,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE learning_cache (
            cache_key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE learning_pdf_cache (
            file_path TEXT PRIMARY KEY,
            bytes BLOB NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await _createRegionalResultsTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createRegionalResultsTables(db);
      },
    );
    return _openedDatabase!;
  }

  Future<void> close() async {
    await _openedDatabase?.close();
    _openedDatabase = null;
  }

  @override
  Future<String?> read(String key) async {
    if (kIsWeb) return _secureStorage.read(key: '$_webPrefix$key');
    final rows = await (await _db).query(
      'learning_cache',
      columns: ['value'],
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> write(String key, String value) async {
    if (kIsWeb) {
      await _secureStorage.write(key: '$_webPrefix$key', value: value);
      return;
    }
    await (await _db).insert(
      'learning_cache',
      {
        'cache_key': key,
        'value': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(String key) async {
    if (kIsWeb) {
      await _secureStorage.delete(key: '$_webPrefix$key');
      return;
    }
    await (await _db).delete(
      'learning_cache',
      where: 'cache_key = ?',
      whereArgs: [key],
    );
  }

  @override
  Future<void> clearPrivateData() async {
    await clearLocalBinaryFiles();
    if (kIsWeb) {
      final values = await _secureStorage.readAll();
      for (final key in values.keys) {
        if (key.startsWith(_webPrefix) &&
            key != '${_webPrefix}appearance_preferences_v1') {
          await _secureStorage.delete(key: key);
        }
      }
      return;
    }
    final db = await _db;
    await db.delete(
      'learning_cache',
      where: 'cache_key <> ?',
      whereArgs: ['appearance_preferences_v1'],
    );
    await db.delete('learning_pdf_cache');
    await db.delete('quiz_attempts');
    await db.delete('official_regional_results');
  }

  Future<void> _createRegionalResultsTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quiz_attempts (
        id TEXT PRIMARY KEY NOT NULL,
        student_id TEXT NOT NULL,
        quiz_id TEXT,
        subject TEXT NOT NULL,
        assessment TEXT NOT NULL,
        score INTEGER NOT NULL CHECK (score >= 0),
        total_questions INTEGER NOT NULL CHECK (total_questions > 0),
        percentage REAL NOT NULL CHECK (percentage BETWEEN 0 AND 100),
        answers TEXT NOT NULL DEFAULT '[]',
        review TEXT NOT NULL DEFAULT '[]',
        exam_mode TEXT NOT NULL DEFAULT 'practice'
          CHECK (exam_mode IN ('practice', 'mock_exam', 'regional_exam')),
        exam_year TEXT CHECK (
          exam_year IS NULL OR exam_year IN (
            '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
          )
        ),
        release_status TEXT NOT NULL DEFAULT 'released'
          CHECK (release_status IN ('released', 'pending_release', 'published')),
        published_at TEXT,
        published_by_admin_id TEXT,
        completed_at TEXT NOT NULL,
        CHECK (
          (exam_mode = 'regional_exam'
            AND exam_year IS NOT NULL
            AND release_status IN ('pending_release', 'published'))
          OR (exam_mode <> 'regional_exam' AND release_status = 'released')
        ),
        CHECK (
          release_status <> 'pending_release'
          OR (published_at IS NULL AND published_by_admin_id IS NULL)
        )
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS official_regional_results (
        id TEXT PRIMARY KEY NOT NULL,
        student_id TEXT NOT NULL,
        student_username TEXT NOT NULL,
        roll_no TEXT,
        exam_year TEXT NOT NULL CHECK (exam_year IN (
          '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
        )),
        subject TEXT NOT NULL CHECK (subject IN (
          'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
          'Citizenship', 'አማርኛ'
        )),
        score INTEGER NOT NULL CHECK (score >= 0),
        total_questions INTEGER NOT NULL CHECK (total_questions > 0),
        percentage REAL NOT NULL CHECK (percentage BETWEEN 0 AND 100),
        status TEXT NOT NULL CHECK (status IN ('Promoted', 'Needs Support')),
        source TEXT NOT NULL CHECK (
          source IN ('submitted_exam', 'admin_upload')
        ),
        published_at TEXT NOT NULL,
        published_by_admin_id TEXT NOT NULL,
        UNIQUE (student_id, exam_year, subject),
        CHECK (score <= total_questions)
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_quiz_attempts_release
      ON quiz_attempts(release_status, exam_year, subject)
    ''');
  }

  @override
  Future<List<int>?> readPdf(String filePath) async {
    if (kIsWeb) {
      final bytes = await readLocalBinaryFile('$_pdfStoragePrefix$filePath');
      if (bytes != null) return bytes;
      final encoded =
          await _secureStorage.read(key: '${_webPrefix}pdf_$filePath');
      return encoded == null ? null : base64Decode(encoded);
    }
    final rows = await (await _db).query(
      'learning_pdf_cache',
      columns: ['bytes'],
      where: 'file_path = ?',
      whereArgs: [filePath],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final bytes = rows.first['bytes'];
    if (bytes is Uint8List && bytes.isEmpty) {
      return readLocalBinaryFile('$_pdfStoragePrefix$filePath');
    }
    if (bytes is List<int> && bytes.isEmpty) {
      return readLocalBinaryFile('$_pdfStoragePrefix$filePath');
    }
    if (bytes is Uint8List) return bytes.toList(growable: false);
    if (bytes is List<int>) return bytes;
    throw const FormatException('The cached PDF data is invalid.');
  }

  @override
  Future<void> writePdf(String filePath, List<int> bytes) async {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'PDF cannot be empty.');
    }
    if (bytes.length > _maxCachedPdfBytes) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'PDFs cannot exceed 100 MB.',
      );
    }
    await writeLocalBinaryFile('$_pdfStoragePrefix$filePath', bytes);
    if (kIsWeb) return;
    await (await _db).insert(
      'learning_pdf_cache',
      {
        'file_path': filePath,
        'bytes': Uint8List(0),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deletePdf(String filePath) async {
    await deleteLocalBinaryFile('$_pdfStoragePrefix$filePath');
    if (kIsWeb) {
      await _secureStorage.delete(key: '${_webPrefix}pdf_$filePath');
      return;
    }
    await (await _db).delete(
      'learning_pdf_cache',
      where: 'file_path = ?',
      whereArgs: [filePath],
    );
  }
}
