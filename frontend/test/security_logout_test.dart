import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';

void main() {
  testWidgets('logout clears shared-device state without widget exceptions',
      (tester) async {
    final repository = _LogoutTestAuthRepository();
    final privateCache = <String, String>{'child-result': 'private score'};
    var cleanupUserId = '';
    final provider = AuthProvider(
      loginUseCase: LoginUseCase(repository),
      registerUserUseCase: RegisterUserUseCase(repository),
      recoverPasswordUseCase: RecoverPasswordUseCase(repository),
      logoutUseCase: LogoutUseCase(repository),
      getCurrentUserUseCase: GetCurrentUserUseCase(repository),
      authRepository: repository,
      onLogoutCleanup: (user) async {
        cleanupUserId = user?.id ?? '';
        privateCache.clear();
      },
    );
    provider.setUsername('student.eight');
    provider.setPassword('StrongPassword123!');
    await provider.login();

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Consumer<AuthProvider>(
            builder: (context, auth, _) => Scaffold(
              body: Column(
                children: [
                  Text(auth.user?.fullName ?? 'Signed out'),
                  FilledButton(
                    onPressed: () => auth.logout(),
                    child: const Text('Logout'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Grade Eight Student'), findsOneWidget);
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    expect(find.text('Signed out'), findsOneWidget);
    expect(provider.user, isNull);
    expect(cleanupUserId, 'student-id');
    expect(privateCache, isEmpty);
    expect(tester.takeException(), isNull);
    provider.dispose();
  });
}

class _LogoutTestAuthRepository implements AuthRepository {
  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async =>
      const AuthUserEntity(
        id: 'student-id',
        username: 'student.eight',
        fullName: 'Grade Eight Student',
        role: UserRole.student,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
        gradeSection: 'Grade 8',
      );

  @override
  Future<void> logout() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
