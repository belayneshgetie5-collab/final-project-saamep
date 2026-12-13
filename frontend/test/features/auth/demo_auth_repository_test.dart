import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';

void main() {
  late DemoAuthRepository repository;

  setUp(() {
    repository = DemoAuthRepository(
      demoRepository: InMemoryDemoRepository(),
    );
  });

  final demoCredentials = <UserRole, String>{
    UserRole.student: 'seble',
    UserRole.teacher: 'teacher_abay',
    UserRole.parent: 'parent_mengstu',
    UserRole.admin: 'admin_mau',
  };

  for (final entry in demoCredentials.entries) {
    test('demo login activates the ${entry.key.name} dashboard', () async {
      final user = await repository.login(
        username: entry.value,
        password: 'password123',
        selectedRole: entry.key,
      );

      expect(user.role, entry.key);
      expect(user.status, AccountStatus.active);
      expect(user.school, RegistrationEntity.school);
      expect(await repository.getCurrentUser(), same(user));
    });
  }

  test('demo login rejects an invalid or mismatched credential', () async {
    await expectLater(
      repository.login(
        username: 'unknown_user',
        password: 'password123',
        selectedRole: UserRole.student,
      ),
      throwsA(isA<InvalidCredentialsFailure>()),
    );
    await expectLater(
      repository.login(
        username: 'seble',
        password: 'password123',
        selectedRole: UserRole.teacher,
      ),
      throwsA(isA<RoleMismatchFailure>()),
    );
  });

  test('logout clears the in-memory demo session', () async {
    await repository.login(
      username: 'seble',
      password: 'password123',
      selectedRole: UserRole.student,
    );

    await repository.logout();

    expect(await repository.getCurrentUser(), isNull);
  });
}
