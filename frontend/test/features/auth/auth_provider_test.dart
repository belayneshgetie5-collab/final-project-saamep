import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/constants/app_constants.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/presentation/navigation/user_role_presentation.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';

void main() {
  late _FakeAuthRepository repository;
  late AuthProvider provider;

  setUp(() {
    repository = _FakeAuthRepository();
    provider = AuthProvider(
      loginUseCase: LoginUseCase(repository),
      registerUserUseCase: RegisterUserUseCase(repository),
      recoverPasswordUseCase: RecoverPasswordUseCase(repository),
      logoutUseCase: LogoutUseCase(repository),
      getCurrentUserUseCase: GetCurrentUserUseCase(repository),
      authRepository: repository,
    );
  });

  tearDown(() => provider.dispose());

  test('empty login input is rejected before repository invocation', () async {
    expect(await provider.login(), isNull);
    expect(provider.errorMessage, 'Enter your username or email and password.');
    expect(repository.loginCalls, 0);
  });

  test('empty registration fields are rejected locally', () async {
    expect(await provider.register(), isNull);
    expect(provider.fieldError(AuthFormField.fullName), isNotNull);
    expect(provider.fieldError(AuthFormField.password), isNotNull);
    expect(repository.registrationCalls, 0);
  });

  test('grade validation only accepts Grade 8', () {
    expect(AppConstants.isGradeSection('Grade 9'), isFalse);
    expect(AppConstants.isGradeSection('Grade 8 / Section A'), isTrue);
    for (final grade in const [6, 9, 10, 11, 12]) {
      expect(
        AppConstants.isGradeSection('Grade $grade'),
        isFalse,
        reason: 'Grade $grade is not offered',
      );
    }
  });

  test('Pending users are blocked with the MAU approval message', () async {
    provider.setUsername('student01');
    provider.setPassword('StrongPass1!');
    repository.loginFailure = const PendingApprovalFailure();

    expect(await provider.login(), isNull);
    expect(provider.errorMessage, 'Your account is pending Admin approval.');
    expect(provider.user, isNull);
  });

  test('Active account keeps the returned role for dashboard routing',
      () async {
    provider.setSelectedRole(UserRole.teacher);
    provider.setUsername('teacher01');
    provider.setPassword('StrongPass1!');
    repository.loginResult = _user(role: UserRole.teacher);

    final user = await provider.login();

    expect(user?.status, AccountStatus.active);
    expect(user?.role, UserRole.teacher);
    expect(user?.role.routeName, '/dashboard/teacher');
  });

  test('teacher can update only profile fields and recovery details', () async {
    repository.loginResult = _user(role: UserRole.teacher);
    provider.setSelectedRole(UserRole.teacher);
    provider.setUsername('teacher01');
    provider.setPassword('StrongPass1!');
    await provider.login();

    expect(
      await provider.updateTeacherProfile(
        fullName: 'Updated Teacher',
        specialization: 'Mathematics',
      ),
      isTrue,
    );
    expect(provider.user?.fullName, 'Updated Teacher');
    expect(provider.user?.role, UserRole.teacher);
    expect(provider.user?.status, AccountStatus.active);

    expect(
      await provider.updateTeacherSecurityQuestion(
        securityQuestion: 'First school?',
        securityAnswer: 'Example answer',
      ),
      isTrue,
    );
    expect(provider.user?.toString(), isNot(contains('Example answer')));
    expect(repository.savedSecurityAnswer, 'Example answer');
  });

  test('teacher password update delegates current-password verification', () async {
    repository.loginResult = _user(role: UserRole.teacher);
    provider.setSelectedRole(UserRole.teacher);
    provider.setUsername('teacher01');
    provider.setPassword('StrongPass1!');
    await provider.login();

    expect(
      await provider.changeTeacherPassword(
        currentPassword: 'StrongPass1!',
        newPassword: 'Another-Strong-Password-1!',
      ),
      isTrue,
    );
    expect(repository.newPassword, 'Another-Strong-Password-1!');
  });

  test('logout clears the authenticated teacher profile', () async {
    repository.loginResult = _user(role: UserRole.teacher);
    provider.setSelectedRole(UserRole.teacher);
    provider.setUsername('teacher01');
    provider.setPassword('StrongPass1!');
    await provider.login();

    await provider.logout();

    expect(provider.user, isNull);
    expect(repository.logoutCalls, 1);
  });

  test('valid signup is submitted and displays Pending confirmation', () async {
    provider.setSelectedRole(UserRole.student);
    provider.setFormValue(AuthFormField.fullName, 'A Student');
    provider.setFormValue(AuthFormField.username, 'student01');
    provider.setFormValue(AuthFormField.email, 'student01@example.edu');
    provider.setFormValue(AuthFormField.gradeSection, 'Grade 8 / Section A');
    provider.setFormValue(AuthFormField.gender, 'Female');
    provider.setFormValue(AuthFormField.proofReference, 'ID-REFERENCE-01');
    provider.setFormValue(AuthFormField.password, 'StrongPass1!');
    provider.setFormValue(AuthFormField.confirmPassword, 'StrongPass1!');
    provider.setFormValue(
      AuthFormField.securityQuestion,
      AuthProvider.securityQuestions.first,
    );
    provider.setFormValue(AuthFormField.securityAnswer, 'Blue Nile');

    final receipt = await provider.register();

    expect(receipt?.status, 'Pending');
    expect(provider.statusMessage, contains('Pending Admin Approval'));
    expect(repository.registrationCalls, 1);
  });

  test('valid parent signup normalizes @seble and the linked username',
      () async {
    provider.setSelectedRole(UserRole.parent);
    provider.setFormValue(AuthFormField.fullName, 'Jery Shibabaw');
    provider.setFormValue(AuthFormField.username, '@seble');
    provider.setFormValue(AuthFormField.email, 'jery@example.edu');
    provider.setFormValue(AuthFormField.parentId, 'PARENT-01');
    provider.setFormValue(
      AuthFormField.linkedStudentUsername,
      '@student_01',
    );
    provider.setFormValue(AuthFormField.password, 'StrongPass1!');
    provider.setFormValue(AuthFormField.confirmPassword, 'StrongPass1!');
    provider.setFormValue(
      AuthFormField.securityQuestion,
      AuthProvider.securityQuestions.first,
    );
    provider.setFormValue(AuthFormField.securityAnswer, 'tiloma');

    final receipt = await provider.register();

    expect(receipt?.status, 'Pending');
    expect(repository.lastRegistration?.username, 'seble');
    expect(repository.lastRegistration?.linkedStudentUsername, 'student_01');
    expect(repository.registrationCalls, 1);
  });

  test('accepts the 32-character username limit after stripping @', () async {
    final username = '@${List<String>.filled(32, 'a').join()}';
    provider.setSelectedRole(UserRole.student);
    provider.setFormValue(AuthFormField.fullName, 'A Student');
    provider.setFormValue(AuthFormField.username, username);
    provider.setFormValue(AuthFormField.email, 'long.username@example.edu');
    provider.setFormValue(AuthFormField.gradeSection, 'Grade 8 / Section A');
    provider.setFormValue(AuthFormField.gender, 'Female');
    provider.setFormValue(AuthFormField.proofReference, 'ID-REFERENCE-02');
    provider.setFormValue(AuthFormField.password, 'StrongPass1!');
    provider.setFormValue(AuthFormField.confirmPassword, 'StrongPass1!');
    provider.setFormValue(
      AuthFormField.securityQuestion,
      AuthProvider.securityQuestions.first,
    );
    provider.setFormValue(AuthFormField.securityAnswer, 'Blue Nile');

    final receipt = await provider.register();

    expect(receipt?.status, 'Pending');
    expect(
      repository.lastRegistration?.username,
      List<String>.filled(32, 'a').join(),
    );
    expect(repository.registrationCalls, 1);
  });

  test('invalid username separators and backend field limits block submission',
      () async {
    final oversizedPassword = List<String>.filled(129, 'P').join();
    provider.setSelectedRole(UserRole.student);
    provider.setFormValue(
      AuthFormField.fullName,
      List<String>.filled(121, 'A').join(),
    );
    provider.setFormValue(AuthFormField.username, '@jery..1861');
    provider.setFormValue(
      AuthFormField.gradeSection,
      List<String>.filled(81, 'G').join(),
    );
    provider.setFormValue(AuthFormField.password, oversizedPassword);
    provider.setFormValue(
      AuthFormField.confirmPassword,
      oversizedPassword,
    );
    provider.setFormValue(
      AuthFormField.securityQuestion,
      AuthProvider.securityQuestions.first,
    );
    provider.setFormValue(AuthFormField.securityAnswer, 'x');

    expect(await provider.register(), isNull);
    expect(provider.fieldError(AuthFormField.fullName), isNotNull);
    expect(provider.fieldError(AuthFormField.username), isNotNull);
    expect(provider.fieldError(AuthFormField.gradeSection), isNotNull);
    expect(provider.fieldError(AuthFormField.password), isNotNull);
    expect(provider.fieldError(AuthFormField.securityAnswer), isNotNull);
    expect(repository.registrationCalls, 0);
  });
}

AuthUserEntity _user({UserRole role = UserRole.student}) => AuthUserEntity(
      id: 'mau-1',
      username: 'student01',
      fullName: 'MAU User',
      role: role,
      status: AccountStatus.active,
      school: RegistrationEntity.school,
      mustChangePassword: false,
    );

class _FakeAuthRepository implements AuthRepository {
  int loginCalls = 0;
  int registrationCalls = 0;
  RegistrationEntity? lastRegistration;
  AuthFailure? loginFailure;
  AuthUserEntity loginResult = _user();
  String? savedSecurityAnswer;
  String? newPassword;
  int logoutCalls = 0;

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    loginCalls++;
    if (loginFailure != null) throw loginFailure!;
    return loginResult;
  }

  @override
  Future<RegistrationReceiptEntity> register(
    RegistrationEntity request,
  ) async {
    registrationCalls++;
    lastRegistration = request;
    return RegistrationReceiptEntity(
      registrationId: 'reg-1',
      username: request.username,
      role: request.role,
      status: 'Pending',
      school: RegistrationEntity.school,
    );
  }

  @override
  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username) async =>
      const RecoveryQuestionEntity(username: 'student01', question: 'School?');

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {}

  @override
  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      loginResult;

  @override
  Future<AuthUserEntity?> getCurrentUser() async => null;

  @override
  Future<void> logout() async {
    logoutCalls++;
  }

  @override
  Future<int> syncQueuedRegistrations() async => 0;

  @override
  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async =>
      AuthUserEntity(
        id: loginResult.id,
        username: loginResult.username,
        fullName: fullName,
        role: loginResult.role,
        status: loginResult.status,
        school: loginResult.school,
        mustChangePassword: loginResult.mustChangePassword,
        specialization: specialization,
      );

  @override
  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    savedSecurityAnswer = securityAnswer;
    return loginResult;
  }

  @override
  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    this.newPassword = newPassword;
    return loginResult;
  }

  @override
  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  }) async =>
      loginResult;

  @override
  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      loginResult;

  @override
  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      loginResult;
}
