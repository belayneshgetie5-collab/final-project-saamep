import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/auth_user_entity.dart';
import '../../domain/entities/registration_entity.dart';
import '../../domain/failures/auth_failures.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_sqflite_datasource.dart';
import '../models/registration_model.dart';

class LocalRegistrationFallbackRepository implements AuthRepository {
  const LocalRegistrationFallbackRepository(
      {required AuthLocalDataSource local})
      : _local = local;

  final AuthLocalDataSource _local;

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<RegistrationReceiptEntity> register(
    RegistrationEntity request,
  ) async {
    try {
      await _local.enqueueRegistration(RegistrationModel.fromEntity(request));
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
    throw const RegistrationQueuedFailure();
  }

  @override
  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    throw const FirebaseSetupRequiredFailure();
  }

  @override
  Future<AuthUserEntity?> getCurrentUser() async => null;

  @override
  Future<void> logout() async {
    try {
      await _local.clearSession();
    } on DatabaseException {
      throw const LocalStorageFailure();
    } on PlatformException {
      throw const LocalStorageFailure();
    }
  }

  @override
  Future<int> syncQueuedRegistrations() async => 0;
}
