import 'learning_entities.dart';

abstract interface class LearningRepository {
  Future<int> loadAtRiskThreshold();
  Future<void> syncPendingWrites();
  Future<List<LearningMaterial>> loadMaterials({
    String? subject,
    String? grade,
    String? chapter,
    String? type,
  });
  Future<List<LearningMaterial>> loadStudentBooks(
    String courseId, {
    String? type,
    String? chapterId,
    String? query,
  });
  Future<LearningMaterial> loadStudentBook(String materialId);
  Future<bool> isStudentBookOffline(String materialId);
  Future<void> saveStudentBookOffline(LearningMaterial material);
  Future<void> removeStudentBookOffline(String materialId);
  Future<void> updateStudentBookProgress({
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  });
  Future<LearningMaterial> saveMaterial(MaterialDraft draft, {String? id});
  Future<LearningMaterial> uploadMaterial(
    MaterialDraft draft, {
    required String fileName,
    required List<int> bytes,
    String? id,
  });
  Future<LearningMaterial> saveMaterialLink(
    MaterialDraft draft, {
    required String url,
    String? id,
  });
  Future<void> deleteMaterial(String id);
  Future<List<LearningQuestion>> loadQuestions({
    String? subject,
    String? grade,
    String? chapter,
    bool includeAnswerKey = false,
  });
  Future<List<int>> loadPdfBytes(LearningMaterial material);
  Future<LearningQuestion> saveQuestion(QuestionDraft draft, {String? id});
  Future<void> deleteQuestion(String id);
  Future<LearningResult> submitQuiz(QuizSubmission submission);
  Future<List<QuizAttempt>> loadAttempts();
  Future<List<LearningStudyPlan>> loadStudyPlans();
  Future<void> requestParentLink(String studentUsername);
  Future<ParentLearningDashboard> loadParentDashboard();
  Future<List<StudentPerformance>> loadTeacherPerformance();
  Future<List<TeacherStudyPlanQueueItem>> loadTeacherStudyPlanQueue();
  Future<TeacherContributionSummary> loadTeacherContributionSummary();
  Future<TeacherAnalyticsReport> loadTeacherAnalytics({
    String? subject,
    int? grade,
    String? assessmentType,
  });
  Future<TeacherStudentDetail> loadTeacherStudentPerformance(
    String studentUserId,
  );
  Future<LearningStudyPlan> assignStudyPlan({
    required String studentUserId,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    int? grade,
    String? weakTopic,
    List<StudyPlanDay> roadmapContent = const [],
    List<String> attachedMaterialIds = const [],
    List<String> attachedVideoIds = const [],
    List<String> attachedQuizIds = const [],
    String guidance = '',
    double? triggerScore,
    String? triggerAssessment,
  });
  Future<LearningStudyPlan> updateStudyPlan({
    required String id,
    required String studentUserId,
    required String subject,
    required int durationDays,
    required List<String> weakChapters,
    required int grade,
    required String weakTopic,
    required List<StudyPlanDay> roadmapContent,
    required List<String> attachedMaterialIds,
    required List<String> attachedVideoIds,
    required List<String> attachedQuizIds,
    String guidance = '',
    double? triggerScore,
    String? triggerAssessment,
  });
  Future<void> deleteStudyPlan(String id);
  Future<LearningStudyPlan> updateStudyPlanProgress({
    required String id,
    required List<int> completedDays,
  });
  Future<ExplanationResult> explainQuestion({
    required String questionId,
    required String attemptId,
    required String studentChoice,
    bool offlineMode = false,
  });
  Future<SignedMaterialUpload> createPdfUpload({
    required String fileName,
    required String contentType,
  });
  Future<void> uploadPdf({
    required SignedMaterialUpload upload,
    required List<int> bytes,
    String contentType = 'application/pdf',
  });
  Future<String> createPdfDownloadUrl(String materialId);
  Future<void> refresh();
}

abstract interface class LearningSessionDataCleaner {
  Future<void> clearPrivateSessionData();
}

abstract interface class QuizLearningRepository {
  Future<List<LearningQuiz>> loadQuizzes({
    String? subject,
    int? grade,
    String examType = 'CHAPTER_QUIZ',
  });
  Future<LearningQuiz> saveQuiz(LearningQuizDraft draft, {String? id});
  Future<void> deleteQuiz(String id);
  Future<List<LearningQuizQuestion>> loadQuizQuestions(
    String quizId, {
    bool includeAnswerKey = false,
  });
  Future<LearningQuizQuestion> saveQuizQuestion(
    String quizId,
    LearningQuizQuestionDraft draft, {
    String? id,
  });
  Future<void> deleteQuizQuestion(String quizId, String questionId);
  Future<LearningQuizResult> submitLearningQuiz(
    String quizId,
    List<LearningQuizAnswer> answers,
  );
  Future<ExplanationResult> explainLearningQuizQuestion({
    required String questionId,
    required String resultId,
    required String studentChoice,
    bool offlineMode = false,
  });
}

abstract interface class StudentExamPortalRepository {
  Future<List<StudentExamPaper>> loadStudentExams({
    required String examMode,
    String? examYear,
  });
  Future<StudentExamSession> unlockStudentExam(
    String examId, {
    String? pin,
    bool ethicsCertified = false,
  });
  Future<LearningQuizResult> submitStudentExam(
    String examId,
    String sessionToken,
    List<LearningQuizAnswer> answers,
  );
}

abstract interface class VideoLearningRepository {
  Future<List<LearningVideo>> loadVideos({
    String? subject,
    int? grade,
  });
  Future<LearningVideo> saveVideo(LearningVideoDraft draft, {String? id});
  Future<void> deleteVideo(String id);
}
