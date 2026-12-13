import '../entities/auth_user_entity.dart';
import '../repositories/auth_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repository);

  final AuthRepository _repository;

  Future<AuthUserEntity> call({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) {
    return _repository.login(
      username: username,
      password: password,
      selectedRole: selectedRole,
    );
  }
}
