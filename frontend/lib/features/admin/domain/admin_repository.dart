import '../../auth/domain/entities/auth_user_entity.dart';
import 'admin_entities.dart';

abstract interface class AdminRepository {
  Future<List<AdminUser>> loadUsers({
    UserRole? role,
    AccountStatus? status,
    String search = '',
  });
  Future<List<ParentStudentLink>> loadParentStudentLinks();
  Future<List<AdminScore>> loadScores({String? studentUserId});
  Future<AdminAnalytics> loadAnalytics();
  Future<AdminDatabaseStatus> loadDatabaseStatus();
  Future<AdminPlatformSettings> loadSettings();
  Future<AdminUser> createTeacher({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String department,
  });
  Future<AdminUser> updateUser({
    required String id,
    required String fullName,
    String? gradeSection,
    String? gender,
    String? department,
  });
  Future<void> setUserStatus(
    String id,
    AccountStatus status, {
    String? gradeSection,
  });
  Future<void> rejectPendingUser(String id);
  Future<void> resetPassword(String id, String newPassword);
  Future<void> deleteUser(String id);
  Future<ParentStudentLink> createParentStudentLink({
    required String parentUserId,
    required String studentUserId,
  });
  Future<void> setLinkStatus(String id, AccountStatus status);
  Future<AdminScore> recordScore({
    required String studentUserId,
    required String subject,
    required String assessment,
    required double score,
    required double maximumScore,
  });
  Future<List<AdminScore>> recordScores(List<AdminScoreDraft> scores);
  Future<AdminPlatformSettings> saveSettings(AdminPlatformSettings settings);
  Future<AdminBackup> createBackup();
  Future<int> seedDatabase();
  Future<int> resetDemoScores();
  Future<void> refresh();
}
