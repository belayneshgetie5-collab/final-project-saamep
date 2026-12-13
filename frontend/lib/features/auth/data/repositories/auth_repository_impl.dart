import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../../domain/failures/auth_failures.dart';
import '../../../../core/network/socket_exception_stub.dart'
    if (dart.library.io) 'dart:io' show SocketException;
import '../../domain/entities/auth_user_entity.dart';
import '../../domain/entities/registration_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/preferred_language_repository.dart';
import '../../domain/repositories/parent_profile_repository.dart';
import '../datasources/auth_local_sqflite_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_user_model.dart';
import '../models/registration_model.dart';

class AuthRepositoryImpl
    implements
        AuthRepository,
        ParentProfileRepository,
        StudentProfileRepository,
        PreferredLanguageRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required AuthLocalDataSource local,
  })  : _remote = remote,
        _local = local;

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;

  @override
  Future<void> updatePreferredLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'am') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    final remote = _remote;
    if (remote is PreferredLanguageRemoteDataSource) {
      await (remote as PreferredLanguageRemoteDataSource)
          .updatePreferredLanguage(languageCode);
    }
    final cached = await _local.getCachedUser();
    if (cached != null) {
      await _local.cacheUser(cached.withLanguage(languageCode));
    }
  }

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    try {
      final user = await _remote.login(
        username: username,
        password: password,
        selectedRole: selectedRole,
      );
      if (user.status != AccountStatus.active ||
          user.school != RegistrationEntity.school) {
        throw const AuthServiceFailure();
      }
      await _local.cacheUser(user);
      return user;
    } on PendingApprovalFailure {
      await _local.clearSession();
      rethrow;
    } on AccountSuspendedFailure {
      await _local.clearSession();
      rethrow;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (error) {
      switch (error.code) {
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-credential':
        case 'invalid-email':
          throw const InvalidCredentialsFailure();
        case 'network-request-failed':
          throw const NetworkFailure();
        default:
          throw const AuthServiceFailure();
      }
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable' ||
          error.code == 'network-request-failed') {
        throw const NetworkFailure();
      }
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException catch (error) {
      if (error.code == 'service_unconfigured') {
        throw const AuthServiceFailure();
      }
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<RegistrationReceiptEntity> register(
    RegistrationEntity request,
  ) async {
    final model = RegistrationModel.fromEntity(request);
    try {
      final receipt = await _remote.register(model);
      if (!const {'pending', 'active'}.contains(receipt.status.toLowerCase()) ||
          receipt.school != RegistrationEntity.school) {
        throw const AuthServiceFailure();
      }
      return receipt;
    } on NetworkFailure {
      return _queueRegistration(model);
    } on AuthFailure {
      rethrow;
    } on http.ClientException {
      return _queueRegistration(model);
    } on SocketException {
      return _queueRegistration(model);
    } on TimeoutException {
      return _queueRegistration(model);
    } on AuthRemoteException catch (error) {
      if (error.code == 'service_unconfigured' ||
          error.code == 'network_error') {
        if (error.code == 'network_error') {
          return _queueRegistration(model);
        }
        throw const AuthServiceFailure();
      }
      throw _registrationFailure(error.code);
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    }
  }

  AuthFailure _registrationFailure(String code) {
    switch (code) {
      case 'username_taken':
        return const UsernameTakenFailure();
      case 'student_link_not_found':
      case 'parent_link_invalid':
        return const ParentLinkFailure();
      case 'network_error':
        return const NetworkFailure();
      default:
        return const AuthServiceFailure();
    }
  }

  Future<RegistrationReceiptEntity> _queueRegistration(
    RegistrationModel model,
  ) async {
    try {
      await _local.enqueueRegistration(model);
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
    throw const RegistrationQueuedFailure();
  }

  @override
  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username) async {
    if (username.trim().isEmpty) {
      throw const InvalidCredentialsFailure();
    }
    try {
      final question = await _remote.getRecoveryQuestion(username.trim());
      return RecoveryQuestionEntity(
          username: username.trim(), question: question);
    } on AuthFailure {
      rethrow;
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    }
  }

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {
    try {
      await _remote.recoverPassword(
        username: username.trim(),
        securityAnswer: securityAnswer.trim(),
        newPassword: newPassword,
      );
    } on AuthFailure {
      rethrow;
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    }
  }

  @override
  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    try {
      final user = await _remote.completeCredentialSetup(
        newPassword: newPassword,
        securityQuestion: securityQuestion,
        securityAnswer: securityAnswer,
      );
      if (user.status != AccountStatus.active) {
        throw const AuthServiceFailure();
      }
      await _local.cacheUser(user);
      return user;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on FirebaseException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async {
    try {
      final user = await _remote.updateTeacherProfile(
        fullName: fullName,
        specialization: specialization,
      );
      return await _cacheTeacherProfile(user);
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    try {
      final user = await _remote.updateTeacherSecurityQuestion(
        securityQuestion: securityQuestion,
        securityAnswer: securityAnswer,
      );
      return await _cacheTeacherProfile(user);
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = await _remote.changeTeacherPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return await _cacheTeacherProfile(user);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const InvalidCredentialsFailure();
      }
      if (error.code == 'network-request-failed') {
        throw const NetworkFailure();
      }
      throw const AuthServiceFailure();
    } on AuthFailure {
      rethrow;
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  }) async {
    try {
      return await _cacheParentProfile(
        await _remote.updateParentProfile(fullName: fullName, relation: relation),
      );
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    try {
      return await _cacheParentProfile(
        await _remote.updateParentSecurityQuestion(
          securityQuestion: securityQuestion,
          securityAnswer: securityAnswer,
        ),
      );
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      return await _cacheParentProfile(
        await _remote.changeParentPassword(
          currentPassword: currentPassword,
          newPassword: newPassword,
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const InvalidCredentialsFailure();
      }
      if (error.code == 'network-request-failed') {
        throw const NetworkFailure();
      }
      throw const AuthServiceFailure();
    } on AuthFailure {
      rethrow;
    } on http.ClientException {
      throw const NetworkFailure();
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on AuthRemoteException {
      throw const AuthServiceFailure();
    } on FormatException {
      throw const AuthServiceFailure();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<AuthUserEntity> updateStudentProfile({
    required String fullName,
  }) async {
    final remote = _remote;
    if (remote is! StudentProfileRemoteDataSource) {
      throw const AuthServiceFailure();
    }
    return _cacheStudentProfile(
      await (remote as StudentProfileRemoteDataSource)
          .updateStudentProfile(fullName: fullName),
    );
  }

  @override
  Future<AuthUserEntity> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final remote = _remote;
    if (remote is! StudentProfileRemoteDataSource) {
      throw const AuthServiceFailure();
    }
    return _cacheStudentProfile(
      await (remote as StudentProfileRemoteDataSource)
          .updateStudentSecurityQuestion(
        securityQuestion: securityQuestion,
        securityAnswer: securityAnswer,
      ),
    );
  }

  @override
  Future<AuthUserEntity> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final remote = _remote;
    if (remote is! StudentProfileRemoteDataSource) {
      throw const AuthServiceFailure();
    }
    final updated = await remote.changeTeacherPassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    return _cacheStudentProfile(updated);
  }

  Future<AuthUserEntity> _cacheParentProfile(AuthUserModel user) async {
    if (user.role != UserRole.parent ||
        user.status != AccountStatus.active ||
        user.school != RegistrationEntity.school) {
      throw const AuthServiceFailure();
    }
    await _local.cacheUser(user);
    return user;
  }

  Future<AuthUserEntity> _cacheTeacherProfile(AuthUserModel user) async {
    if (user.role != UserRole.teacher ||
        user.status != AccountStatus.active ||
        user.school != RegistrationEntity.school) {
      throw const AuthServiceFailure();
    }
    await _local.cacheUser(user);
    return user;
  }

  Future<AuthUserEntity> _cacheStudentProfile(AuthUserModel user) async {
    if (user.role != UserRole.student ||
        user.status != AccountStatus.active ||
        user.school != RegistrationEntity.school) {
      throw const AuthServiceFailure();
    }
    await _local.cacheUser(user);
    return user;
  }

  @override
  Future<AuthUserEntity?> getCurrentUser() async {
    try {
      final user = await _remote.currentProfile();
      if (user == null) {
        await _local.clearSession();
        return null;
      }
      if (user.status != AccountStatus.active ||
          user.school != RegistrationEntity.school) {
        await _local.clearSession();
        return null;
      }
      await _local.cacheUser(user);
      return user;
    } on NetworkFailure {
      return _offlineCachedUser();
    } on PendingApprovalFailure {
      await _local.clearSession();
      return null;
    } on AccountSuspendedFailure {
      await _local.clearSession();
      return null;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        return _offlineCachedUser();
      }
      rethrow;
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable' ||
          error.code == 'network-request-failed') {
        return _offlineCachedUser();
      }
      rethrow;
    } on http.ClientException {
      return _offlineCachedUser();
    } on SocketException {
      return _offlineCachedUser();
    } on TimeoutException {
      return _offlineCachedUser();
    }
  }

  Future<AuthUserEntity?> _offlineCachedUser() async {
    try {
      final cached = await _local.getCachedUser();
      if (cached == null ||
          cached.status != AccountStatus.active ||
          cached.school != RegistrationEntity.school) {
        return null;
      }
      return cached.asOfflineSnapshot();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _remote.logout();
    } on FirebaseAuthException {
      throw const AuthServiceFailure();
    } on FirebaseException {
      throw const AuthServiceFailure();
    } finally {
      try {
        await _local.clearSession();
      } on DatabaseException {
        throw const LocalStorageFailure();
      } on PlatformException {
        throw const LocalStorageFailure();
      }
    }
  }

  @override
  Future<int> syncQueuedRegistrations() async {
    final queued = await _local.getQueuedRegistrations();
    var synced = 0;
    for (final item in queued) {
      final request = RegistrationModel.fromSecurePayload(item.payload);
      try {
        final receipt = await _remote.register(request);
        if (!const {'pending', 'active'}
                .contains(receipt.status.toLowerCase()) ||
            receipt.school != RegistrationEntity.school) {
          await _local.removeQueuedRegistration(item.id);
          continue;
        }
        await _local.removeQueuedRegistration(item.id);
        synced++;
      } on NetworkFailure {
        return synced;
      } on http.ClientException {
        return synced;
      } on SocketException {
        return synced;
      } on TimeoutException {
        return synced;
      } on AuthRemoteException catch (error) {
        if (error.code == 'network_error' ||
            error.code == 'service_unconfigured') {
          return synced;
        }
        await _local.removeQueuedRegistration(item.id);
      } on AuthFailure {
        // Permanent validation failures must not keep sensitive payloads queued.
        await _local.removeQueuedRegistration(item.id);
      }
    }
    return synced;
  }
}
