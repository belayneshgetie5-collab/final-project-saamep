import 'package:flutter/foundation.dart';

import '../../auth/domain/entities/auth_user_entity.dart';
import '../../auth/domain/entities/registration_entity.dart';
import 'demo_entities.dart';

abstract interface class DemoRepository implements Listenable {
  List<DemoAccount> get accounts;
  List<DemoMaterial> get materials;
  List<DemoQuestion> get questions;
  List<DemoQuiz> get quizzes;
  List<DemoQuiz> get pastExams;
  List<DemoQuiz> get mockExams;
  List<DemoQuizResult> get quizResults;
  List<DemoParentLink> get parentLinks;
  List<DemoStudyPlan> get studyPlans;
  List<String> get subjects;
  int get atRiskThreshold;
  DemoMaterialProgress? materialProgressFor(String username, String materialId);
  bool isMaterialOfflineFor(String username, String materialId);
  String? explanationFor(String username, String questionId, String choice);
  void cacheExplanationFor(
    String username,
    String questionId,
    String choice,
    String explanation,
  );
  void saveMaterialOfflineFor(String username, String materialId);
  void removeMaterialOfflineFor(String username, String materialId);
  void updateMaterialProgressFor({
    required String username,
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  });

  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole role,
  });
  RegistrationReceiptEntity register(RegistrationEntity registration);
  RecoveryQuestionEntity recoveryQuestion(String username);
  void recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  });
  DemoQuizResult submitQuiz({
    required String username,
    required String subject,
    required List<int> answers,
    String assessmentType = 'Quiz',
    String? quizId,
  });
  bool verifyExamGateway({
    required String username,
    required String examId,
    String? pin,
    required bool ethicsCertified,
  });
  int masteryFor(String username, String subject);
  List<DemoQuizResult> resultsFor(String username);
  List<DemoStudyPlan> plansFor(String username);
  void addMaterial(DemoMaterial material);
  void updateMaterial(DemoMaterial material);
  void deleteMaterial(String id);
  void addQuestion(DemoQuestion question);
  void updateQuestion(DemoQuestion question);
  void deleteQuestion(String id);
  void addQuiz(DemoQuiz quiz);
  void updateQuiz(DemoQuiz quiz);
  void deleteQuiz(String id);
  DemoParentLink requestParentLink({
    required String parentUsername,
    required String studentUsername,
  });
  void setParentLinkStatus(String id, AccountStatus status);
  DemoStudyPlan createStudyPlan({
    required String username,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    String guidance = '',
    List<String> resourceIds = const [],
    String? grade,
    String? weakTopic,
    String? title,
    String? titleAm,
    String? weakTopicAm,
    String? guidanceAm,
    List<String> dailyFocus = const [],
    List<String> dailyFocusAm = const [],
    List<String> weakChaptersAm = const [],
    List<String> videoIds = const [],
    List<String> quizIds = const [],
    bool assignedByTeacher = true,
    int? triggerScore,
    String? triggerAssessment,
    String? triggerAssessmentAm,
  });
  void updateStudyPlan({
    required String id,
    required int durationDays,
    required String guidance,
    List<String>? weakChapters,
    String? weakTopic,
    String? title,
    String? titleAm,
    String? weakTopicAm,
    String? guidanceAm,
    List<String>? dailyFocus,
    List<String>? dailyFocusAm,
    List<String>? weakChaptersAm,
    List<String>? resourceIds,
    List<String>? videoIds,
    List<String>? quizIds,
  });
  void setStudyPlanDayCompleted({
    required String id,
    required int day,
    required bool completed,
  });
  void deleteStudyPlan(String id);
  void setAccountStatus(String username, AccountStatus status);
  DemoAccount updateAccountProfile({
    required String username,
    required String fullName,
    String? gradeSection,
    String? specialization,
    String? relation,
    bool verifyGrade = false,
  });
  void updateStudentSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  });
  AuthUserEntity changeStudentPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  });
  void updateParentSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  });
  AuthUserEntity changeParentPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  });
  void deleteAccount(String username);
  DemoAccount createTeacher({
    required String fullName,
    required String username,
    required String password,
    bool mustChangePassword = false,
    String securityQuestion = 'What was the name of your first school?',
    String securityAnswer = 'password123',
  });
  void resetPassword(String username, String password);
  void completeCredentialSetup({
    required String username,
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  });
  AuthUserEntity updateTeacherProfile({
    required String username,
    required String fullName,
    required String specialization,
  });
  void updateTeacherSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  });
  AuthUserEntity changeTeacherPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  });
}
