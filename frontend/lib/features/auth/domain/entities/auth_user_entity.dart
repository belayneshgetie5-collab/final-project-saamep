enum UserRole { student, teacher, parent, admin }

enum AccountStatus { pending, active, suspended }

class AuthUserEntity {
  const AuthUserEntity({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.status,
    required this.school,
    required this.mustChangePassword,
    this.isOfflineSession = false,
    this.sessionCacheMinutes = 1440,
    this.specialization,
    this.relation,
    this.securityQuestion,
    this.gradeSection,
    this.gender,
    this.preferredLanguage = 'en',
    this.parentIdCode,
  });

  final String id;
  final String username;
  final String fullName;
  final UserRole role;
  final AccountStatus status;
  final String school;
  final bool mustChangePassword;
  final int sessionCacheMinutes;
  final String? specialization;
  final String? relation;
  final String? securityQuestion;
  final String? gradeSection;
  final String? gender;
  final String preferredLanguage;
  final String? parentIdCode;

  /// An offline snapshot can be stale; clients should restrict sensitive actions.
  final bool isOfflineSession;

  AuthUserEntity asOfflineSnapshot() => AuthUserEntity(
        id: id,
        username: username,
        fullName: fullName,
        role: role,
        status: status,
        school: school,
        mustChangePassword: mustChangePassword,
        isOfflineSession: true,
        sessionCacheMinutes: sessionCacheMinutes,
        specialization: specialization,
        relation: relation,
        securityQuestion: securityQuestion,
        gradeSection: gradeSection,
        gender: gender,
        preferredLanguage: preferredLanguage,
        parentIdCode: parentIdCode,
      );

  AuthUserEntity withPreferredLanguage(String languageCode) => AuthUserEntity(
        id: id,
        username: username,
        fullName: fullName,
        role: role,
        status: status,
        school: school,
        mustChangePassword: mustChangePassword,
        isOfflineSession: isOfflineSession,
        sessionCacheMinutes: sessionCacheMinutes,
        specialization: specialization,
        relation: relation,
        securityQuestion: securityQuestion,
        gradeSection: gradeSection,
        gender: gender,
        preferredLanguage: languageCode,
        parentIdCode: parentIdCode,
      );
}
