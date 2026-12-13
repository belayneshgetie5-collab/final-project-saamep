enum RegistrationRole { student, parent }

class RegistrationEntity {
  const RegistrationEntity({
    required this.role,
    required this.fullName,
    required this.username,
    required this.email,
    required this.password,
    required this.securityQuestion,
    required this.securityAnswer,
    this.gradeSection,
    this.linkedStudentUsername,
    this.gender,
    this.proofReference,
    this.parentId,
  });

  static const school = 'MAU Community School';

  final RegistrationRole role;
  final String fullName;
  final String username;
  final String email;
  final String password;
  final String securityQuestion;
  final String securityAnswer;
  final String? gradeSection;
  final String? linkedStudentUsername;
  final String? gender;
  final String? proofReference;
  final String? parentId;
}

class RegistrationReceiptEntity {
  const RegistrationReceiptEntity({
    required this.registrationId,
    required this.username,
    required this.role,
    required this.status,
    required this.school,
  });

  final String registrationId;
  final String username;
  final RegistrationRole role;
  final String status;
  final String school;
}

class RecoveryQuestionEntity {
  const RecoveryQuestionEntity({
    required this.username,
    required this.question,
  });

  final String username;
  final String question;
}
