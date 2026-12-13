import '../repositories/auth_repository.dart';

class SyncQueuedRegistrationsUseCase {
  const SyncQueuedRegistrationsUseCase(this._repository);

  final AuthRepository _repository;

  Future<int> call() => _repository.syncQueuedRegistrations();
}
