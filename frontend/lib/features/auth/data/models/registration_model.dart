import 'dart:convert';
import 'dart:math';

import '../../domain/entities/registration_entity.dart';
import '../../domain/value_objects/username_rules.dart';

class RegistrationModel extends RegistrationEntity {
  const RegistrationModel({
    required super.role,
    required super.fullName,
    required super.username,
    required super.email,
    required super.password,
    required super.securityQuestion,
    required super.securityAnswer,
    super.gradeSection,
    super.linkedStudentUsername,
    super.gender,
    super.proofReference,
    super.parentId,
    this.requestId = '',
  });

  final String requestId;

  factory RegistrationModel.fromEntity(RegistrationEntity entity) {
    return RegistrationModel(
      role: entity.role,
      fullName: entity.fullName,
      username: entity.username,
      email: entity.email,
      password: entity.password,
      securityQuestion: entity.securityQuestion,
      securityAnswer: entity.securityAnswer,
      gradeSection: entity.gradeSection,
      linkedStudentUsername: entity.linkedStudentUsername,
      gender: entity.gender,
      proofReference: entity.proofReference,
      parentId: entity.parentId,
      requestId: _newRequestId(),
    );
  }

  factory RegistrationModel.fromSecurePayload(String payload) {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid queued registration.');
    }
    final roleName = decoded['role']?.toString().toLowerCase();
    final role = RegistrationRole.values.where(
      (value) => value.name == roleName,
    );
    if (role.isEmpty) {
      throw const FormatException('Invalid queued registration role.');
    }
    final email = decoded['email'];
    if (email is! String || email.trim().isEmpty) {
      throw const FormatException(
        'This saved registration predates the required email field. '
        'Please submit the registration again while online.',
      );
    }
    return RegistrationModel(
      role: role.first,
      fullName: decoded['fullName'] as String,
      username: decoded['username'] as String,
      email: email,
      password: decoded['password'] as String,
      securityQuestion: decoded['securityQuestion'] as String,
      securityAnswer: decoded['securityAnswer'] as String,
      gradeSection: decoded['gradeSection'] as String?,
      linkedStudentUsername: decoded['linkedStudentUsername'] as String?,
      gender: decoded['gender'] as String?,
      proofReference: decoded['proofReference'] as String?,
      parentId: decoded['parentId'] as String?,
      requestId: decoded['requestId'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role == RegistrationRole.student ? 'Student' : 'Parent',
        'fullName': fullName.trim(),
        'username': UsernameRules.normalize(username),
        'email': email.trim().toLowerCase(),
        'password': password,
        'school': RegistrationEntity.school,
        'securityQuestion': securityQuestion,
        'securityAnswer': securityAnswer.trim(),
        if (role == RegistrationRole.student)
          'gradeSection': gradeSection?.trim(),
        if (role == RegistrationRole.student) 'gender': gender,
        if (role == RegistrationRole.student)
          'proofReference': proofReference?.trim(),
        if (parentId != null && parentId!.trim().isNotEmpty)
          'parentId': parentId!.trim(),
        if (role == RegistrationRole.parent)
          'linkedStudentUsername':
              UsernameRules.normalize(linkedStudentUsername ?? ''),
      };

  String toSecurePayload() => jsonEncode({...toJson(), 'requestId': requestId});

  static String _newRequestId() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}

class RegistrationReceiptModel extends RegistrationReceiptEntity {
  const RegistrationReceiptModel({
    required super.registrationId,
    required super.username,
    required super.role,
    required super.status,
    required super.school,
  });

  factory RegistrationReceiptModel.fromJson(Map<String, dynamic> json) {
    final role = RegistrationRole.values.where(
      (value) => value.name == json['role']?.toString().toLowerCase(),
    );
    if (role.isEmpty) {
      throw const FormatException('Invalid registration role.');
    }
    return RegistrationReceiptModel(
      registrationId: json['registrationId'] as String,
      username: json['username'] as String,
      role: role.first,
      status: json['status'] as String,
      school: json['school'] as String,
    );
  }

  Map<String, Object?> toMap() => {
        'registration_id': registrationId,
        'username': username,
        'role': role.name,
        'status': status,
        'school': school,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
}
