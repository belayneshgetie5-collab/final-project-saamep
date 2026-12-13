import 'package:flutter/foundation.dart';

import '../../domain/demo_entities.dart';
import '../../domain/demo_repository.dart';
import '../../../auth/domain/entities/auth_user_entity.dart';

class DemoProvider extends ChangeNotifier {
  DemoProvider({required DemoRepository repository})
      : _repository = repository {
    _repository.addListener(_onRepositoryChanged);
  }

  final DemoRepository _repository;

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }

  void _onRepositoryChanged() => notifyListeners();

  List<DemoAccount> get accounts => _repository.accounts;
  List<DemoMaterial> get materials => _repository.materials;
  List<DemoQuestion> get questions => _repository.questions;
  List<DemoQuiz> get quizzes => _repository.quizzes;
  List<DemoQuiz> get pastExams => _repository.pastExams;
  List<DemoQuiz> get mockExams => _repository.mockExams;
  List<DemoQuizResult> get quizResults => _repository.quizResults;
  List<DemoParentLink> get parentLinks => _repository.parentLinks;
  List<DemoStudyPlan> get studyPlans => _repository.studyPlans;
  List<String> get subjects => _repository.subjects;
  int get atRiskThreshold => _repository.atRiskThreshold;
  DemoMaterialProgress? materialProgressFor(
          String username, String materialId) =>
      _repository.materialProgressFor(username, materialId);
  bool isMaterialOfflineFor(String username, String materialId) =>
      _repository.isMaterialOfflineFor(username, materialId);
  String? explanationFor(String username, String questionId, String choice) =>
      _repository.explanationFor(username, questionId, choice);
  void cacheExplanationFor(
    String username,
    String questionId,
    String choice,
    String explanation,
  ) {
    _repository.cacheExplanationFor(
      username,
      questionId,
      choice,
      explanation,
    );
  }

  void saveMaterialOfflineFor(String username, String materialId) {
    _repository.saveMaterialOfflineFor(username, materialId);
  }

  void removeMaterialOfflineFor(String username, String materialId) {
    _repository.removeMaterialOfflineFor(username, materialId);
  }

  void updateMaterialProgressFor({
    required String username,
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  }) {
    _repository.updateMaterialProgressFor(
      username: username,
      materialId: materialId,
      lastChapterIndex: lastChapterIndex,
      progressPercent: progressPercent,
    );
  }

  int masteryFor(String username, String subject) =>
      _repository.masteryFor(username, subject);

  List<DemoQuizResult> resultsFor(String username) =>
      _repository.resultsFor(username);

  List<DemoStudyPlan> plansFor(String username) =>
      _repository.plansFor(username);

  DemoQuizResult submitQuiz({
    required String username,
    required String subject,
    required List<int> answers,
    String assessmentType = 'Quiz',
    String? quizId,
  }) {
    final result = _repository.submitQuiz(
      username: username,
      subject: subject,
      answers: answers,
      assessmentType: assessmentType,
      quizId: quizId,
    );
    return result;
  }

  bool verifyExamGateway({
    required String username,
    required String examId,
    String? pin,
    required bool ethicsCertified,
  }) =>
      _repository.verifyExamGateway(
        username: username,
        examId: examId,
        pin: pin,
        ethicsCertified: ethicsCertified,
      );

  void addMaterial(DemoMaterial material) {
    _repository.addMaterial(material);
  }

  void updateMaterial(DemoMaterial material) {
    _repository.updateMaterial(material);
  }

  void deleteMaterial(String id) {
    _repository.deleteMaterial(id);
  }

  void addQuestion(DemoQuestion question) {
    _repository.addQuestion(question);
  }

  void updateQuestion(DemoQuestion question) {
    _repository.updateQuestion(question);
  }

  void deleteQuestion(String id) {
    _repository.deleteQuestion(id);
  }

  void addQuiz(DemoQuiz quiz) {
    _repository.addQuiz(quiz);
  }

  void updateQuiz(DemoQuiz quiz) {
    _repository.updateQuiz(quiz);
  }

  void deleteQuiz(String id) {
    _repository.deleteQuiz(id);
  }

  DemoParentLink requestParentLink({
    required String parentUsername,
    required String studentUsername,
  }) {
    final link = _repository.requestParentLink(
      parentUsername: parentUsername,
      studentUsername: studentUsername,
    );
    return link;
  }

  void setParentLinkStatus(String id, AccountStatus status) {
    _repository.setParentLinkStatus(id, status);
  }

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
  }) {
    final plan = _repository.createStudyPlan(
      username: username,
      subject: subject,
      durationDays: durationDays,
      weakChapters: weakChapters,
      guidance: guidance,
      resourceIds: resourceIds,
      grade: grade,
      weakTopic: weakTopic,
      title: title,
      titleAm: titleAm,
      weakTopicAm: weakTopicAm,
      guidanceAm: guidanceAm,
      dailyFocus: dailyFocus,
      dailyFocusAm: dailyFocusAm,
      weakChaptersAm: weakChaptersAm,
      videoIds: videoIds,
      quizIds: quizIds,
      assignedByTeacher: assignedByTeacher,
      triggerScore: triggerScore,
      triggerAssessment: triggerAssessment,
      triggerAssessmentAm: triggerAssessmentAm,
    );
    return plan;
  }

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
  }) {
    _repository.updateStudyPlan(
      id: id,
      durationDays: durationDays,
      guidance: guidance,
      weakChapters: weakChapters,
      weakTopic: weakTopic,
      title: title,
      titleAm: titleAm,
      weakTopicAm: weakTopicAm,
      guidanceAm: guidanceAm,
      dailyFocus: dailyFocus,
      dailyFocusAm: dailyFocusAm,
      weakChaptersAm: weakChaptersAm,
      resourceIds: resourceIds,
      videoIds: videoIds,
      quizIds: quizIds,
    );
  }

  void setStudyPlanDayCompleted({
    required String id,
    required int day,
    required bool completed,
  }) {
    _repository.setStudyPlanDayCompleted(
      id: id,
      day: day,
      completed: completed,
    );
  }

  void deleteStudyPlan(String id) {
    _repository.deleteStudyPlan(id);
  }

  void refresh() => notifyListeners();

  void setAccountStatus(String username, AccountStatus status) {
    _repository.setAccountStatus(username, status);
  }

  DemoAccount updateAccountProfile({
    required String username,
    required String fullName,
    String? relation,
  }) {
    final account = _repository.updateAccountProfile(
      username: username,
      fullName: fullName,
      relation: relation,
    );
    return account;
  }

  void updateParentSecurityQuestion({
    required String username,
    required String securityQuestion,
    required String securityAnswer,
  }) {
    _repository.updateParentSecurityQuestion(
      username: username,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
  }

  AuthUserEntity changeParentPassword({
    required String username,
    required String currentPassword,
    required String newPassword,
  }) {
    final user = _repository.changeParentPassword(
      username: username,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    return user;
  }

  DemoAccount createTeacher({
    required String fullName,
    required String username,
    required String password,
    String securityQuestion = 'What was the name of your first school?',
    String securityAnswer = 'password123',
  }) {
    final account = _repository.createTeacher(
      fullName: fullName,
      username: username,
      password: password,
      securityQuestion: securityQuestion,
      securityAnswer: securityAnswer,
    );
    return account;
  }

  void resetPassword(String username, String password) {
    _repository.resetPassword(username, password);
  }
}
