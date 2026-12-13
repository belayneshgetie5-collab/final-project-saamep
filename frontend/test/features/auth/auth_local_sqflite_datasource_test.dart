import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:saamep_frontend/features/auth/data/datasources/auth_local_sqflite_datasource.dart';
import 'package:saamep_frontend/features/auth/data/models/auth_user_model.dart';
import 'package:saamep_frontend/features/auth/data/models/registration_model.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';

void main() {
  late Directory tempDirectory;
  late _MemorySecretStorage secretStorage;
  late AuthLocalSqfliteDataSource local;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('saamep-auth-test-');
    secretStorage = _MemorySecretStorage();
    local = AuthLocalSqfliteDataSource(
      secretStorage: secretStorage,
      databasePath: path.join(tempDirectory.path, 'auth.sqlite'),
    );
  });

  tearDown(() async {
    await local.close();
    await tempDirectory.delete(recursive: true);
  });

  test('active profile is cached and restored from SQFlite', () async {
    const user = AuthUserModel(
      id: 'firebase-uid',
      username: 'student01',
      fullName: 'MAU Student',
      role: UserRole.student,
      status: AccountStatus.active,
      school: RegistrationEntity.school,
      mustChangePassword: false,
      gradeSection: 'Grade 8 / Section A',
      gender: 'Female',
    );

    await local.cacheUser(user);
    final restored = await local.getCachedUser();

    expect(restored?.username, user.username);
    expect(restored?.role, UserRole.student);
    expect(restored?.status, AccountStatus.active);
    expect(restored?.gradeSection, user.gradeSection);
    expect(restored?.gender, user.gender);
  });

  test('version 5 local sessions upgrade without losing the cached profile',
      () async {
    final legacyDb = await openDatabase(
      path.join(tempDirectory.path, 'auth.sqlite'),
      version: 5,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE auth_session (
            session_id INTEGER PRIMARY KEY,
            user_id TEXT NOT NULL,
            username TEXT NOT NULL,
            full_name TEXT NOT NULL,
            role TEXT NOT NULL,
            status TEXT NOT NULL,
            school TEXT NOT NULL,
            must_change_password INTEGER NOT NULL,
            session_cache_minutes INTEGER NOT NULL,
            specialization TEXT,
            relation TEXT,
            cached_at TEXT NOT NULL
          )
        ''');
        await db.insert('auth_session', {
          'session_id': 1,
          'user_id': 'student-uid',
          'username': 'student01',
          'full_name': 'MAU Student',
          'role': 'student',
          'status': 'active',
          'school': RegistrationEntity.school,
          'must_change_password': 0,
          'session_cache_minutes': 1440,
          'cached_at': DateTime.now().toUtc().toIso8601String(),
        });
      },
    );
    await legacyDb.close();

    final restored = await local.getCachedUser();

    expect(restored?.username, 'student01');
    expect(restored?.gradeSection, isNull);
    expect(restored?.gender, isNull);
  });

  test('registration queue stores secret payload outside SQLite rows',
      () async {
    const request = RegistrationModel(
      role: RegistrationRole.student,
      fullName: 'MAU Student',
      username: 'student01',
      email: 'student01@example.edu',
      password: 'StrongPass1!',
      securityQuestion: 'First school?',
      securityAnswer: 'Blue Nile',
      gradeSection: 'Grade 8 / Section A',
    );

    await local.enqueueRegistration(request);
    final queued = await local.getQueuedRegistrations();
    final db = await openDatabase(
      path.join(tempDirectory.path, 'auth.sqlite'),
      readOnly: true,
    );
    final columns = await db.rawQuery('PRAGMA table_info(registration_queue)');
    await db.close();

    expect(queued, hasLength(1));
    expect(RegistrationModel.fromSecurePayload(queued.single.payload).password,
        request.password);
    expect(columns.map((row) => row['name']), isNot(contains('password')));
    expect(
      secretStorage.values.values
          .any((value) => value.contains(request.password)),
      isTrue,
    );
  });

  test('clearing session removes cached account data', () async {
    const user = AuthUserModel(
      id: 'firebase-uid',
      username: 'parent01',
      fullName: 'MAU Parent',
      role: UserRole.parent,
      status: AccountStatus.active,
      school: RegistrationEntity.school,
      mustChangePassword: false,
    );

    await local.cacheUser(user);
    await local.clearSession();

    expect(await local.getCachedUser(), isNull);
  });

  test('Parent student requests persist idempotently in local SQLite',
      () async {
    const parent = AuthUserModel(
      id: 'parent-uid',
      username: 'parent01',
      fullName: 'MAU Parent',
      role: UserRole.parent,
      status: AccountStatus.active,
      school: RegistrationEntity.school,
      mustChangePassword: false,
    );
    await local.cacheUser(parent);

    final db = await openDatabase(
      path.join(tempDirectory.path, 'auth.sqlite'),
    );
    final request = {
      'id': 'link-1',
      'parent_user_id': parent.id,
      'student_user_id': null,
      'student_username': 'student01',
      'parent_id_code': 'MAU-PARENT-001',
      'status': 'pending',
    };
    await db.insert('parent_student_links', request);
    await expectLater(
      db.insert('parent_student_links', {
        ...request,
        'id': 'link-duplicate',
        'student_username': 'STUDENT01',
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(await db.query('parent_student_links'), hasLength(1));
    await db.close();
  });
}

class _MemorySecretStorage implements AuthSecretStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}
