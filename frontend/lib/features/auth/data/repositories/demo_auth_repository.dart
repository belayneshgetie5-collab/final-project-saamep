import '../../domain/entities/auth_user_entity.dart';
import '../../domain/entities/registration_entity.dart';
import '../../domain/failures/auth_failures.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/parent_profile_repository.dart';
import '../../domain/repositories/preferred_language_repository.dart';
import '../../../demo/domain/demo_repository.dart';

class DemoAuthRepository
    implements
        AuthRepository,
        ParentProfileRepository,
        StudentProfileRepository,
        PreferredLanguageRepository {
  DemoAuthRepository({required DemoRepository demoRepository})
      : _demoRepository = demoRepository;

  final DemoRepository _demoRepository;
  AuthUserEntity? _currentUser;
  final Map<String, String> _preferredLanguages = {};

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    final user = await _demoRepository.login(
      username: username,
      password: password,
      role: selectedRole,
    );
    _currentUser = user.withPreferredLanguage(
      _preferredLanguages[user.username] ?? user.preferredLanguage,
    );
    return _currentUser!;
  }

  @override
  Future<void> updatePreferredLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'am') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    final user = _currentUser;
    if (user == null) return;
    _preferredLanguages[user.username] = languageCode;
    _currentUser = user.withPreferredLanguage(languageCode);
  }

  @override
  Future<RegistrationReceiptEntity> register(
    RegistrationEntity request,
  ) async =>
      _demoRepository.register(request);

  @override
  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username) async =>
      _demoRepository.recoveryQuestion(username);

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {
    _demoRepository.recoverPassword(
      username: username,
      securityAnswer: securityAnswer,
      newPassword: newPassword,
    );
  }

  @override
  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final current = _currentUser;
    if (current == null || !current.mustChangePassword) {
      throw const AuthServiceFailure();
    }
    _demoRepository.completeCredentialSetup(
      username: current.username,
      newPassword: newPassword,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
    _currentUser = await _demoRepository.login(
      username: current.username,
      password: newPassword,
      role: current.role,
    );
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async {
    final current = _requireTeacher();
    _currentUser = _demoRepository.updateTeacherProfile(
      username: current.username,
      fullName: fullName,
      specialization: specialization,
    );
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final current = _requireTeacher();
    _demoRepository.updateTeacherSecurityQuestion(
      username: current.username,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
    return current;
  }

  @override
  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = _requireTeacher();
    _currentUser = _demoRepository.changeTeacherPassword(
      username: current.username,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  }) async {
    final current = _requireParent();
    _currentUser = _demoRepository
        .updateAccountProfile(
          username: current.username,
          fullName: fullName,
          relation: relation,
        )
        .user;
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final current = _requireParent();
    _demoRepository.updateParentSecurityQuestion(
      username: current.username,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
    return current;
  }

  @override
  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = _requireParent();
    _currentUser = _demoRepository.changeParentPassword(
      username: current.username,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateStudentProfile({
    required String fullName,
  }) async {
    final current = _requireStudent();
    _currentUser = _demoRepository
        .updateAccountProfile(
          username: current.username,
          fullName: fullName,
        )
        .user;
    return _currentUser!;
  }

  @override
  Future<AuthUserEntity> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final current = _requireStudent();
    _demoRepository.updateStudentSecurityQuestion(
      username: current.username,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
    return current;
  }

  @override
  Future<AuthUserEntity> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = _requireStudent();
    _currentUser = _demoRepository.changeStudentPassword(
      username: current.username,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    return _currentUser!;
  }

  AuthUserEntity _requireStudent() {
    final current = _currentUser;
    if (current == null ||
        current.role != UserRole.student ||
        current.status != AccountStatus.active) {
      throw const AuthServiceFailure();
    }
    return current;
  }

  AuthUserEntity _requireTeacher() {
    final current = _currentUser;
    if (current == null ||
        current.role != UserRole.teacher ||
        current.status != AccountStatus.active) {
      throw const AuthServiceFailure();
    }
    return current;
  }

  AuthUserEntity _requireParent() {
    final current = _currentUser;
    if (current == null ||
        current.role != UserRole.parent ||
        current.status != AccountStatus.active) {
      throw const AuthServiceFailure();
    }
    return current;
  }

  @override
  Future<AuthUserEntity?> getCurrentUser() async => _currentUser;

  @override
  Future<void> logout() async {
    _currentUser = null;
  }

  @override
  Future<int> syncQueuedRegistrations() async => 0;
}
