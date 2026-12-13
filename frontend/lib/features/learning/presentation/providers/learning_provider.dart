import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/learning/grade8_subjects.dart';
import '../../../../core/network/socket_exception_stub.dart'
    if (dart.library.io) 'dart:io' show SocketException;
import '../../../admin/data/datasources/admin_remote_datasource.dart';
import '../../../auth/domain/entities/auth_user_entity.dart';
import '../../domain/learning_entities.dart';
import '../../domain/learning_repository.dart';
import '../../domain/regional_results.dart';

class LearningProvider extends ChangeNotifier {
  LearningProvider({required LearningRepository repository})
      : _repository = repository;

  final LearningRepository _repository;
  final List<String> subjects = saamepGrade8Subjects;

  UserRole? _role;
  List<LearningMaterial> _materials = const [];
  List<LearningQuestion> _questions = const [];
  List<LearningQuiz> _quizzes = const [];
  List<LearningQuiz> _pastExams = const [];
  List<LearningVideo> _videos = const [];
  List<QuizAttempt> _attempts = const [];
  List<LearningStudyPlan> _studyPlans = const [];
  List<StudentPerformance> _performance = const [];
  List<TeacherStudyPlanQueueItem> _studyPlanQueue = const [];
  TeacherAnalyticsReport? _teacherAnalytics;
  TeacherContributionSummary? _teacherContributionSummary;
  ParentLearningDashboard? _parentDashboard;
  bool _isLoading = true;
  bool _isRefreshing = false;
  int _atRiskThreshold = 50;
  String? _errorMessage;

  List<LearningMaterial> get materials => _materials;
  List<LearningQuestion> get questions => _questions;
  List<LearningQuiz> get quizzes => _quizzes;
  List<LearningQuiz> get pastExams => _pastExams;
  List<LearningVideo> get videos => _videos;
  List<QuizAttempt> get attempts => _attempts;
  List<LearningStudyPlan> get studyPlans => _studyPlans;
  List<StudentPerformance> get performance => _performance;
  List<TeacherStudyPlanQueueItem> get studyPlanQueue => _studyPlanQueue;
  TeacherAnalyticsReport? get teacherAnalytics => _teacherAnalytics;
  TeacherContributionSummary? get teacherContributionSummary =>
      _teacherContributionSummary;
  ParentLearningDashboard? get parentDashboard => _parentDashboard;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  int get atRiskThreshold =>
      _parentDashboard?.atRiskThreshold ?? _atRiskThreshold;
  String? get errorMessage => _errorMessage;

  Future<void> clearSession() async {
    try {
      if (_repository is LearningSessionDataCleaner) {
        await (_repository as LearningSessionDataCleaner)
            .clearPrivateSessionData();
      }
    } finally {
      _role = null;
      _materials = const [];
      _questions = const [];
      _quizzes = const [];
      _pastExams = const [];
      _videos = const [];
      _attempts = const [];
      _studyPlans = const [];
      _performance = const [];
      _studyPlanQueue = const [];
      _teacherAnalytics = null;
      _teacherContributionSummary = null;
      _parentDashboard = null;
      _errorMessage = null;
      _isLoading = false;
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> load(UserRole role) async {
    _role = role;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    await _loadData();
  }

  Future<void> refresh() async {
    _isRefreshing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.refresh();
      await _loadData();
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<LearningMaterial> saveMaterial(MaterialDraft draft, {String? id}) =>
      _mutate(() => _repository.saveMaterial(draft, id: id));

  Future<LearningMaterial> uploadMaterial(
    MaterialDraft draft, {
    required String fileName,
    required List<int> bytes,
    String? id,
  }) =>
      _mutate(() => _repository.uploadMaterial(
            draft,
            fileName: fileName,
            bytes: bytes,
            id: id,
          ));

  Future<LearningMaterial> saveMaterialLink(
    MaterialDraft draft, {
    required String url,
    String? id,
  }) =>
      _mutate(() => _repository.saveMaterialLink(draft, url: url, id: id));

  Future<void> deleteMaterial(String id) =>
      _mutate(() => _repository.deleteMaterial(id));

  VideoLearningRepository? get _videoRepository =>
      _repository is VideoLearningRepository
          ? _repository as VideoLearningRepository
          : null;

  Future<LearningVideo> saveLearningVideo(
    LearningVideoDraft draft, {
    String? id,
  }) async {
    final repository = _videoRepository;
    if (repository == null)
      throw StateError('Video management is unavailable.');
    return _mutate(() => repository.saveVideo(draft, id: id));
  }

  Future<void> deleteLearningVideo(String id) async {
    final repository = _videoRepository;
    if (repository == null)
      throw StateError('Video management is unavailable.');
    await _mutate(() => repository.deleteVideo(id));
  }

  Future<LearningQuestion> saveQuestion(QuestionDraft draft, {String? id}) =>
      _mutate(() => _repository.saveQuestion(draft, id: id));

  QuizLearningRepository? get _quizRepository =>
      _repository is QuizLearningRepository
          ? _repository as QuizLearningRepository
          : null;

  StudentExamPortalRepository? get _examPortalRepository =>
      _repository is StudentExamPortalRepository
          ? _repository as StudentExamPortalRepository
          : null;

  Future<List<StudentExamPaper>> loadStudentExams({
    required String examMode,
    String? examYear,
  }) {
    final repository = _examPortalRepository;
    if (repository == null) {
      throw StateError('The examination portal is unavailable.');
    }
    return repository.loadStudentExams(
      examMode: examMode,
      examYear: examYear,
    );
  }

  Future<StudentExamSession> unlockStudentExam(
    String examId, {
    String? pin,
    bool ethicsCertified = false,
  }) {
    final repository = _examPortalRepository;
    if (repository == null) {
      throw StateError('The examination portal is unavailable.');
    }
    return repository.unlockStudentExam(
      examId,
      pin: pin,
      ethicsCertified: ethicsCertified,
    );
  }

  Future<LearningQuizResult> submitStudentExam(
    String examId,
    String sessionToken,
    List<LearningQuizAnswer> answers,
  ) {
    final repository = _examPortalRepository;
    if (repository == null) {
      throw StateError('The examination portal is unavailable.');
    }
    return repository.submitStudentExam(examId, sessionToken, answers);
  }

  StudentRegionalResultsRepository? get _regionalResultsRepository =>
      _repository is StudentRegionalResultsRepository
          ? _repository as StudentRegionalResultsRepository
          : null;

  Future<void> submitRegionalExam(
    String examId,
    String sessionToken,
    List<LearningQuizAnswer> answers,
  ) {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      throw StateError('Official regional exam submission is unavailable.');
    }
    return repository.submitRegionalExam(
      examId,
      sessionToken,
      [
        for (final answer in answers)
          {
            'questionId': answer.questionId,
            'answer':
                answer.answerIndex == null ? null : 'ABCD'[answer.answerIndex!],
          },
      ],
    );
  }

  Future<StudentRegionalResults> loadStudentRegionalResults() {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      throw StateError('Official results are unavailable.');
    }
    return repository.loadStudentRegionalResults();
  }

  Future<StudentRegionalResults> loadParentRegionalResults(
    String studentId,
  ) {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      throw StateError('Official results are unavailable.');
    }
    return repository.loadParentRegionalResults(studentId);
  }

  Future<LearningQuiz> saveLearningQuiz(
    LearningQuizDraft draft, {
    String? id,
  }) async {
    final repository = _quizRepository;
    if (repository == null) throw StateError('Quiz management is unavailable.');
    return _mutate(() => repository.saveQuiz(draft, id: id));
  }

  Future<void> deleteLearningQuiz(String id) async {
    final repository = _quizRepository;
    if (repository == null) throw StateError('Quiz management is unavailable.');
    await _mutate(() => repository.deleteQuiz(id));
  }

  Future<List<LearningQuizQuestion>> loadLearningQuizQuestions(
    String quizId, {
    bool includeAnswerKey = false,
  }) {
    final repository = _quizRepository;
    if (repository == null) return Future.value(const []);
    return repository.loadQuizQuestions(
      quizId,
      includeAnswerKey: includeAnswerKey,
    );
  }

  Future<LearningQuizQuestion> saveLearningQuizQuestion(
    String quizId,
    LearningQuizQuestionDraft draft, {
    String? id,
  }) async {
    final repository = _quizRepository;
    if (repository == null) throw StateError('Quiz management is unavailable.');
    return _mutate(
      () => repository.saveQuizQuestion(quizId, draft, id: id),
    );
  }

  Future<void> deleteLearningQuizQuestion(
      String quizId, String questionId) async {
    final repository = _quizRepository;
    if (repository == null) throw StateError('Quiz management is unavailable.');
    await _mutate(() => repository.deleteQuizQuestion(quizId, questionId));
  }

  Future<LearningQuizResult> submitLearningQuiz(
    String quizId,
    List<LearningQuizAnswer> answers,
  ) async {
    final repository = _quizRepository;
    if (repository == null)
      throw StateError('Quiz participation is unavailable.');
    return _mutate(() => repository.submitLearningQuiz(quizId, answers));
  }

  Future<ExplanationResult> explainLearningQuizQuestion({
    required String questionId,
    required String resultId,
    required String studentChoice,
    bool offlineMode = false,
  }) async {
    final repository = _quizRepository;
    if (repository == null) {
      throw StateError('Quiz explanations are unavailable.');
    }
    try {
      return await repository.explainLearningQuizQuestion(
        questionId: questionId,
        resultId: resultId,
        studentChoice: studentChoice,
        offlineMode: offlineMode,
      );
    } catch (error) {
      if (offlineMode || _canUseOfflineExplanation(error)) {
        throw StateError('Check Internet Connection.');
      }
      rethrow;
    }
  }

  Future<void> deleteQuestion(String id) =>
      _mutate(() => _repository.deleteQuestion(id));

  Future<LearningResult> submitQuiz(QuizSubmission submission) =>
      _mutate(() => _repository.submitQuiz(submission));

  Future<void> syncPendingWrites() => _repository.syncPendingWrites();

  Future<List<int>> loadPdfBytes(LearningMaterial material) =>
      _repository.loadPdfBytes(material);

  Future<List<LearningMaterial>> loadStudentBooks(
    String courseId, {
    String? type,
    String? chapterId,
    String? query,
  }) =>
      _repository.loadStudentBooks(
        courseId,
        type: type,
        chapterId: chapterId,
        query: query,
      );

  Future<LearningMaterial> loadStudentBook(String materialId) =>
      _repository.loadStudentBook(materialId);

  Future<bool> isStudentBookOffline(String materialId) =>
      _repository.isStudentBookOffline(materialId);

  Future<void> saveStudentBookOffline(LearningMaterial material) =>
      _repository.saveStudentBookOffline(material);

  Future<void> removeStudentBookOffline(String materialId) =>
      _repository.removeStudentBookOffline(materialId);

  Future<void> updateStudentBookProgress({
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  }) =>
      _repository.updateStudentBookProgress(
        materialId: materialId,
        lastChapterIndex: lastChapterIndex,
        progressPercent: progressPercent,
      );

  Future<void> requestParentLink(String studentUsername) =>
      _mutate(() => _repository.requestParentLink(studentUsername));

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
  }) =>
      _mutate(() => _repository.assignStudyPlan(
            studentUserId: studentUserId,
            subject: subject,
            durationDays: durationDays,
            weakChapters: weakChapters,
            grade: grade,
            weakTopic: weakTopic,
            roadmapContent: roadmapContent,
            attachedMaterialIds: attachedMaterialIds,
            attachedVideoIds: attachedVideoIds,
            attachedQuizIds: attachedQuizIds,
            guidance: guidance,
            triggerScore: triggerScore,
            triggerAssessment: triggerAssessment,
          ));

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
  }) =>
      _mutate(() => _repository.updateStudyPlan(
            id: id,
            studentUserId: studentUserId,
            subject: subject,
            durationDays: durationDays,
            weakChapters: weakChapters,
            grade: grade,
            weakTopic: weakTopic,
            roadmapContent: roadmapContent,
            attachedMaterialIds: attachedMaterialIds,
            attachedVideoIds: attachedVideoIds,
            attachedQuizIds: attachedQuizIds,
            guidance: guidance,
            triggerScore: triggerScore,
            triggerAssessment: triggerAssessment,
          ));

  Future<void> deleteStudyPlan(String id) =>
      _mutate(() => _repository.deleteStudyPlan(id));

  Future<LearningStudyPlan> updateStudyPlanProgress({
    required String id,
    required List<int> completedDays,
  }) =>
      _mutate(() => _repository.updateStudyPlanProgress(
            id: id,
            completedDays: completedDays,
          ));

  Future<TeacherStudentDetail> loadTeacherStudentPerformance(
    String studentUserId,
  ) =>
      _repository.loadTeacherStudentPerformance(studentUserId);

  Future<void> loadTeacherAnalytics({
    String? subject,
    int? grade,
    String? assessmentType,
  }) async {
    _errorMessage = null;
    _teacherAnalytics = null;
    try {
      _teacherAnalytics = await _repository.loadTeacherAnalytics(
        subject: subject,
        grade: grade,
        assessmentType: assessmentType,
      );
      _errorMessage = null;
    } catch (error) {
      _errorMessage = _readableError(error);
    } finally {
      notifyListeners();
    }
  }

  Future<ExplanationResult> explainQuestion({
    required String questionId,
    required String attemptId,
    required String studentChoice,
    bool offlineMode = false,
  }) async {
    try {
      return await _repository.explainQuestion(
        questionId: questionId,
        attemptId: attemptId,
        studentChoice: studentChoice,
        offlineMode: offlineMode,
      );
    } catch (error) {
      if (offlineMode || _canUseOfflineExplanation(error)) {
        throw StateError(
          'Check Internet Connection.',
        );
      }
      rethrow;
    }
  }

  Future<SignedMaterialUpload> createPdfUpload({
    required String fileName,
    required String contentType,
  }) =>
      _repository.createPdfUpload(
        fileName: fileName,
        contentType: contentType,
      );

  Future<void> uploadPdf({
    required SignedMaterialUpload upload,
    required List<int> bytes,
    String contentType = 'application/pdf',
  }) =>
      _repository.uploadPdf(
        upload: upload,
        bytes: bytes,
        contentType: contentType,
      );

  Future<String> createPdfDownloadUrl(String materialId) =>
      _repository.createPdfDownloadUrl(materialId);

  Future<T> _mutate<T>(Future<T> Function() action) async {
    _errorMessage = null;
    try {
      final result = await action();
      await _loadData();
      return result;
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _loadData() async {
    final role = _role;
    if (role == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }
    try {
      switch (role) {
        case UserRole.student:
          final values = await Future.wait<Object>([
            _repository.loadMaterials(),
            _repository.loadQuestions(includeAnswerKey: true),
            _quizRepository?.loadQuizzes() ?? Future.value(<LearningQuiz>[]),
            _quizRepository?.loadQuizzes(examType: 'PAST_EXAM') ??
                Future.value(<LearningQuiz>[]),
            _repository.loadAttempts(),
            _repository.loadStudyPlans(),
            _repository.loadAtRiskThreshold(),
            _videoRepository?.loadVideos() ?? Future.value(<LearningVideo>[]),
          ]);
          _materials = values[0] as List<LearningMaterial>;
          _questions = values[1] as List<LearningQuestion>;
          _quizzes = values[2] as List<LearningQuiz>;
          _pastExams = values[3] as List<LearningQuiz>;
          _attempts = values[4] as List<QuizAttempt>;
          _studyPlans = values[5] as List<LearningStudyPlan>;
          _atRiskThreshold = values[6] as int;
          _videos = values[7] as List<LearningVideo>;
          break;
        case UserRole.teacher:
          final values = await Future.wait<Object>([
            _repository.loadMaterials(),
            _repository.loadQuestions(),
            _quizRepository?.loadQuizzes() ?? Future.value(<LearningQuiz>[]),
            _quizRepository?.loadQuizzes(examType: 'PAST_EXAM') ??
                Future.value(<LearningQuiz>[]),
            _repository.loadTeacherPerformance(),
            _repository.loadAtRiskThreshold(),
            _videoRepository?.loadVideos() ?? Future.value(<LearningVideo>[]),
            _repository.loadStudyPlans(),
            _repository.loadTeacherAnalytics(),
            _repository.loadTeacherStudyPlanQueue(),
            _repository.loadTeacherContributionSummary(),
          ]);
          _materials = values[0] as List<LearningMaterial>;
          _questions = values[1] as List<LearningQuestion>;
          _quizzes = values[2] as List<LearningQuiz>;
          _pastExams = values[3] as List<LearningQuiz>;
          _performance = values[4] as List<StudentPerformance>;
          _atRiskThreshold = values[5] as int;
          _videos = values[6] as List<LearningVideo>;
          _studyPlans = values[7] as List<LearningStudyPlan>;
          _teacherAnalytics = values[8] as TeacherAnalyticsReport;
          _studyPlanQueue = values[9] as List<TeacherStudyPlanQueueItem>;
          _teacherContributionSummary =
              values[10] as TeacherContributionSummary;
          break;
        case UserRole.parent:
          try {
            _parentDashboard = await _repository.loadParentDashboard();
          } catch (error) {
            if (!_isLinkPending(error)) rethrow;
            _parentDashboard = null;
          }
          break;
        case UserRole.admin:
          break;
      }
      _errorMessage = null;
    } catch (error) {
      _errorMessage = _readableError(error);
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool _isLinkPending(Object error) =>
      error is AdminRemoteException && error.code == 'LINKED_STUDENT_NOT_FOUND';

  bool _canUseOfflineExplanation(Object error) {
    if (error is AdminRemoteException) {
      return error.code == 'EXPLANATION_UNAVAILABLE';
    }
    return error is http.ClientException ||
        error is SocketException ||
        error is TimeoutException;
  }

  String _readableError(Object error) {
    final message = error.toString();
    final separator = message.indexOf(': ');
    return separator >= 0 ? message.substring(separator + 2) : message;
  }
}
