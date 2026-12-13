import '../entities/auth_user_entity.dart';

abstract interface class ParentProfileRepository {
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
}
