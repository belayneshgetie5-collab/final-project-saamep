import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/auth/data/datasources/auth_local_sqflite_datasource.dart';
import 'package:saamep_frontend/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:saamep_frontend/features/auth/data/models/auth_user_model.dart';
import 'package:saamep_frontend/features/auth/data/models/registration_model.dart';
import 'package:saamep_frontend/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:saamep_frontend/features/auth/data/repositories/local_registration_fallback_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';

void main() {
  late _FakeRemote remote;
  late _FakeLocal local;
  late AuthRepositoryImpl repository;

  setUp(() {
    remote = _FakeRemote();
    local = _FakeLocal();
    repository = AuthRepositoryImpl(remote: remote, local: local);
  });

  test('Active login caches the profile locally', () async {
    final user = await repository.login(
      username: 'student01',
      password: 'StrongPass1!',
      selectedRole: UserRole.student,
    );

    expect(user.status, AccountStatus.active);
    expect(local.cachedUser?.username, 'student01');
  });

  test('Pending login never enters the local active session cache', () async {
    remote.loginError = const PendingApprovalFailure();

    await expectLater(
      repository.login(
        username: 'student01',
        password: 'StrongPass1!',
        selectedRole: UserRole.student,
      ),
      throwsA(isA<PendingApprovalFailure>()),
    );
    expect(local.cachedUser, isNull);
  });

  test('Offline registration queues encrypted payload through local source',
      () async {
    remote.registrationError = http.ClientException(
      'offline',
      Uri.parse('https://api.example.test/auth/register'),
    );

    await expectLater(
      repository.register(_registration()),
      throwsA(isA<RegistrationQueuedFailure>()),
    );
    expect(local.queued.length, 1);
    expect(local.queued.single.password, 'StrongPass1!');
  });

  test('Missing Firebase configuration queues registration without red failure',
      () async {
    final fallback = LocalRegistrationFallbackRepository(local: local);

    await expectLater(
      fallback.register(_registration()),
      throwsA(isA<RegistrationQueuedFailure>()),
    );

    expect(local.queued, hasLength(1));
    expect(
      const RegistrationQueuedFailure().message,
      contains('saved securely on this device'),
    );
    expect(
      const RegistrationQueuedFailure().message,
      isNot(contains('Firebase web configuration is missing')),
    );
  });

  test('registration model strips a leading @ before submitting usernames', () {
    final request = RegistrationModel.fromEntity(
      const RegistrationEntity(
        role: RegistrationRole.parent,
        fullName: 'Jery Shibabaw',
        username: '@SeBle',
        email: 'jery@example.edu',
        password: 'StrongPass1!',
        securityQuestion: 'First school?',
        securityAnswer: 'Tiloma',
        linkedStudentUsername: '@Student_01',
      ),
    );

    final json = request.toJson();
    expect(json['username'], 'seble');
    expect(json['linkedStudentUsername'], 'student_01');
  });

  test('legacy queued registrations report the missing email explicitly', () {
    expect(
      () => RegistrationModel.fromSecurePayload(
        '{"role":"student","fullName":"A Student","username":"student01",'
        '"password":"StrongPass1!","securityQuestion":"First school?",'
        '"securityAnswer":"Blue Nile"}',
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('predates the required email field'),
        ),
      ),
    );
  });
}

RegistrationEntity _registration() => const RegistrationEntity(
      role: RegistrationRole.student,
      fullName: 'A Student',
      username: 'student01',
      email: 'student01@example.edu',
      password: 'StrongPass1!',
      securityQuestion: 'First school?',
      securityAnswer: 'Blue Nile',
      gradeSection: 'Grade 8 / Section A',
    );

class _FakeRemote implements AuthRemoteDataSource {
  AuthFailure? loginError;
  Object? registrationError;

  @override
  Future<AuthUserModel> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    if (loginError != null) throw loginError!;
    return const AuthUserModel(
      id: 'uid-1',
      username: 'student01',
      fullName: 'A Student',
      role: UserRole.student,
      status: AccountStatus.active,
      school: RegistrationEntity.school,
      mustChangePassword: false,
    );
  }

  @override
  Future<RegistrationReceiptModel> register(
    RegistrationModel request,
  ) async {
    if (registrationError != null) throw registrationError!;
    return RegistrationReceiptModel(
      registrationId: 'reg-1',
      username: request.username,
      role: request.role,
      status: 'Pending',
      school: RegistrationEntity.school,
    );
  }

  @override
  Future<String> getRecoveryQuestion(String username) async => 'First school?';

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {}

  @override
  Future<AuthUserModel> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      const AuthUserModel(
        id: 'uid-1',
        username: 'student01',
        fullName: 'A Student',
        role: UserRole.student,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
      );

  @override
  Future<AuthUserModel> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async =>
      AuthUserModel(
        id: 'uid-1',
        username: 'teacher01',
        fullName: fullName,
        role: UserRole.teacher,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
        specialization: specialization,
      );

  @override
  Future<AuthUserModel> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      const AuthUserModel(
        id: 'uid-1',
        username: 'teacher01',
        fullName: 'A Teacher',
        role: UserRole.teacher,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
      );

  @override
  Future<AuthUserModel> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      const AuthUserModel(
        id: 'uid-1',
        username: 'teacher01',
        fullName: 'A Teacher',
        role: UserRole.teacher,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
      );

  @override
  Future<AuthUserModel> updateParentProfile({
    required String fullName,
    required String relation,
  }) async =>
      AuthUserModel(
        id: 'uid-parent',
        username: 'parent01',
        fullName: fullName,
        role: UserRole.parent,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
        relation: relation,
      );

  @override
  Future<AuthUserModel> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      const AuthUserModel(
        id: 'uid-parent',
        username: 'parent01',
        fullName: 'A Parent',
        role: UserRole.parent,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
        relation: 'Guardian',
      );

  @override
  Future<AuthUserModel> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      const AuthUserModel(
        id: 'uid-parent',
        username: 'parent01',
        fullName: 'A Parent',
        role: UserRole.parent,
        status: AccountStatus.active,
        school: RegistrationEntity.school,
        mustChangePassword: false,
        relation: 'Guardian',
      );

  @override
  Future<AuthUserModel?> currentProfile() async => null;

  @override
  Future<void> logout() async {}
}

class _FakeLocal implements AuthLocalDataSource {
  AuthUserModel? cachedUser;
  final queued = <RegistrationModel>[];

  @override
  Future<void> cacheUser(AuthUserModel user) async => cachedUser = user;

  @override
  Future<AuthUserModel?> getCachedUser() async => cachedUser;

  @override
  Future<void> clearSession() async => cachedUser = null;

  @override
  Future<void> enqueueRegistration(RegistrationModel request) async {
    queued.add(request);
  }

  @override
  Future<List<QueuedRegistration>> getQueuedRegistrations() async => [];

  @override
  Future<void> removeQueuedRegistration(String id) async {}
}
