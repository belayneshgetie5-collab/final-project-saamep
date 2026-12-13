import '../../auth/domain/entities/auth_user_entity.dart';

class AdminUser {
  const AdminUser({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    required this.role,
    required this.status,
    required this.school,
    required this.createdAt,
    required this.updatedAt,
    this.gradeSection,
    this.gender,
    this.proofReference,
    this.parentId,
    this.mustChangePassword = false,
    this.department,
    this.linkedStudentId,
    this.linkedStudentUsername,
  });

  final String id;
  final String username;
  final String email;
  final String fullName;
  final UserRole role;
  final AccountStatus status;
  final String school;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? gradeSection;
  final String? gender;
  final String? proofReference;
  final String? parentId;
  final bool mustChangePassword;
  final String? department;
  final String? linkedStudentId;
  final String? linkedStudentUsername;

  bool get isActive => status == AccountStatus.active;
}

class AdminScore {
  const AdminScore({
    required this.id,
    required this.studentUserId,
    required this.studentUsername,
    required this.studentFullName,
    required this.subject,
    required this.assessment,
    required this.score,
    required this.maximumScore,
    required this.percentage,
    required this.recordedAt,
    required this.source,
  });

  final String id;
  final String studentUserId;
  final String studentUsername;
  final String studentFullName;
  final String subject;
  final String assessment;
  final double score;
  final double maximumScore;
  final int percentage;
  final DateTime recordedAt;
  final String source;
}

class AdminScoreDraft {
  const AdminScoreDraft({
    required this.studentUserId,
    required this.subject,
    required this.assessment,
    required this.score,
    required this.maximumScore,
  });

  final String studentUserId;
  final String subject;
  final String assessment;
  final double score;
  final double maximumScore;
}

class ParentStudentLink {
  const ParentStudentLink({
    required this.id,
    required this.parentUserId,
    required this.parentUsername,
    required this.parentFullName,
    required this.studentUserId,
    required this.studentUsername,
    required this.studentFullName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String parentUserId;
  final String parentUsername;
  final String parentFullName;
  final String studentUserId;
  final String studentUsername;
  final String studentFullName;
  final AccountStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class AdminAnalytics {
  const AdminAnalytics({
    required this.totalStudents,
    required this.activeStudents,
    required this.pendingStudents,
    required this.totalTeachers,
    required this.totalParents,
    required this.totalAdmins,
    required this.platformOnline,
    required this.averageScore,
    required this.excellentPercent,
    required this.goodPercent,
    required this.atRiskPercent,
    required this.scoredStudents,
    required this.totalScores,
    required this.genderPerformance,
  });

  final int totalStudents;
  final int activeStudents;
  final int pendingStudents;
  final int totalTeachers;
  final int totalParents;
  final int totalAdmins;
  final bool platformOnline;
  final int averageScore;
  final int excellentPercent;
  final int goodPercent;
  final int atRiskPercent;
  final int scoredStudents;
  final int totalScores;
  final Map<String, int> genderPerformance;
}

class AdminPlatformSettings {
  const AdminPlatformSettings({
    required this.atRiskThreshold,
    required this.approvalRequired,
    required this.sessionCacheMinutes,
  });

  final int atRiskThreshold;
  final bool approvalRequired;
  final int sessionCacheMinutes;

  AdminPlatformSettings copyWith({
    int? atRiskThreshold,
    bool? approvalRequired,
    int? sessionCacheMinutes,
  }) =>
      AdminPlatformSettings(
        atRiskThreshold: atRiskThreshold ?? this.atRiskThreshold,
        approvalRequired: approvalRequired ?? this.approvalRequired,
        sessionCacheMinutes: sessionCacheMinutes ?? this.sessionCacheMinutes,
      );
}

class AdminDatabaseStatus {
  const AdminDatabaseStatus({
    required this.online,
    required this.databaseName,
    required this.serverTime,
    required this.recordCounts,
    required this.lastBackupAt,
  });

  final bool online;
  final String databaseName;
  final DateTime serverTime;
  final Map<String, int> recordCounts;
  final DateTime? lastBackupAt;
}

class AdminBackup {
  const AdminBackup({
    required this.id,
    required this.createdAt,
    required this.recordCounts,
  });

  final String id;
  final DateTime createdAt;
  final Map<String, int> recordCounts;
}
