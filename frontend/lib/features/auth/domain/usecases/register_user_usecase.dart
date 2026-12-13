import '../entities/registration_entity.dart';
import '../repositories/auth_repository.dart';

class RegisterUserUseCase {
  const RegisterUserUseCase(this._repository);

  final AuthRepository _repository;

  Future<RegistrationReceiptEntity> call(RegistrationEntity request) {
    return _repository.register(request);
  }
}
