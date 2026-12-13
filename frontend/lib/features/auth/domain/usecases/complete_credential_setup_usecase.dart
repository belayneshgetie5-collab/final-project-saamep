import '../entities/auth_user_entity.dart';
import '../repositories/auth_repository.dart';

class CompleteCredentialSetupUseCase {
  const CompleteCredentialSetupUseCase(this._repository);

  final AuthRepository _repository;

  Future<AuthUserEntity> call({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    return _repository.completeCredentialSetup(
      newPassword: newPassword,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
  }
}
