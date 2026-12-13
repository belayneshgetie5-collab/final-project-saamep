import '../entities/registration_entity.dart';
import '../repositories/auth_repository.dart';

class RecoverPasswordUseCase {
  const RecoverPasswordUseCase(this._repository);

  final AuthRepository _repository;

  Future<RecoveryQuestionEntity> getQuestion(String username) {
    return _repository.getRecoveryQuestion(username);
  }

  Future<void> call({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) {
    return _repository.recoverPassword(
      username: username,
      securityAnswer: securityAnswer,
      newPassword: newPassword,
    );
  }
}
