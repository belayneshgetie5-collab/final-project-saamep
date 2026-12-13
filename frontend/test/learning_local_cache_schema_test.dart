import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:saamep_frontend/features/learning/data/datasources/learning_local_cache_datasource.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('upgrades the learning cache and enforces regional result uniqueness',
      () async {
    final directory = await Directory.systemTemp.createTemp('saamep-learning-');
    final databasePath = path.join(directory.path, 'learning.sqlite');
    final legacy = await openDatabase(
      databasePath,
      version: 1,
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
      },
    );
    await legacy.close();

    final cache =
        LearningLocalSqliteCacheDataSource(databasePath: databasePath);
    addTearDown(() async {
      await cache.close();
      await directory.delete(recursive: true);
    });
    expect(await cache.read('not-cached'), isNull);
    await cache.close();
    final db = await openDatabase(databasePath, readOnly: true);

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(
      tables.map((row) => row['name']),
      containsAll(['quiz_attempts', 'official_regional_results']),
    );

    await db.close();
    final writableDb = await openDatabase(databasePath);
    await writableDb.insert('official_regional_results', {
      'id': 'official-1',
      'student_id': 'student-1',
      'student_username': 'student.one',
      'exam_year': '2019 E.C.',
      'subject': 'Mathematics',
      'score': 80,
      'total_questions': 100,
      'percentage': 80,
      'status': 'Promoted',
      'source': 'admin_upload',
      'published_at': '2026-12-13T00:00:00Z',
      'published_by_admin_id': 'admin-1',
    });
    await expectLater(
      writableDb.insert('official_regional_results', {
        'id': 'official-2',
        'student_id': 'student-1',
        'student_username': 'student.one',
        'exam_year': '2019 E.C.',
        'subject': 'Mathematics',
        'score': 90,
        'total_questions': 100,
        'percentage': 90,
        'status': 'Promoted',
        'source': 'admin_upload',
        'published_at': '2026-12-13T00:00:00Z',
        'published_by_admin_id': 'admin-1',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await writableDb.close();
  });
}
