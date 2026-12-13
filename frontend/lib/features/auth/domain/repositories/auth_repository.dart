import '../entities/auth_user_entity.dart';
import '../entities/registration_entity.dart';

abstract interface class AuthRepository {
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  });

  Future<RegistrationReceiptEntity> register(RegistrationEntity request);

  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username);

  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  });

  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  });

  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  });

  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AuthUserEntity?> getCurrentUser();

  Future<void> logout();

  Future<int> syncQueuedRegistrations();
}

abstract interface class StudentProfileRepository {
  Future<AuthUserEntity> updateStudentProfile({required String fullName});
  Future<AuthUserEntity> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });
  Future<AuthUserEntity> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  });
}
