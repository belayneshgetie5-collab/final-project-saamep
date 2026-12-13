import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/theme/app_theme.dart';
import 'package:saamep_frontend/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/learning/domain/learning_entities.dart';
import 'package:saamep_frontend/features/learning/domain/learning_repository.dart';
import 'package:saamep_frontend/features/learning/data/datasources/learning_local_cache_datasource.dart';
import 'package:saamep_frontend/features/learning/data/repositories/learning_repository_impl.dart';
import 'package:saamep_frontend/features/learning/presentation/learning_dashboard.dart';
import 'package:saamep_frontend/features/learning/presentation/providers/learning_provider.dart';

void main() {
  test('local explanation cache is keyed by question and student choice',
      () async {
    final remote = _ExplanationRemote();
    final cache = _ExplanationCache();
    final repository = LearningRepositoryImpl(remote: remote, cache: cache);

    final generated = await repository.explainLearningQuizQuestion(
      questionId: 'question-id',
      resultId: 'result-id',
      studentChoice: 'A',
    );
    expect(generated.source, 'groq');
    expect(remote.postCount, 1);
    final cached = await repository.explainLearningQuizQuestion(
      questionId: 'question-id',
      resultId: 'result-id',
      studentChoice: 'A',
      offlineMode: true,
    );
    expect(cached.source, 'cached');
    expect(cached.cached, isTrue);
    final legacyCached = await repository.explainQuestion(
      questionId: 'question-id',
      attemptId: 'attempt-id',
      studentChoice: 'A',
      offlineMode: true,
    );
    expect(legacyCached.source, 'cached');
    expect(legacyCached.cached, isTrue);
    expect(remote.postCount, 1);
    await expectLater(
      repository.explainLearningQuizQuestion(
        questionId: 'question-id',
        resultId: 'result-id',
        studentChoice: 'B',
        offlineMode: true,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Check Internet Connection.',
        ),
      ),
    );
    expect(cache.values.length, 1);
  });

  for (final viewport in const [Size(390, 844), Size(1280, 800)]) {
    for (final examType in ['CHAPTER_QUIZ', 'PAST_EXAM']) {
      testWidgets('Explain This works after submitting $examType at $viewport',
          (tester) async {
        await _mountStudent(tester);
        final repository = _ExplainThisRepository(grade: _grade(tester));
        final provider = LearningProvider(repository: repository);
        addTearDown(provider.dispose);
        await _mountDashboard(tester, provider, size: viewport);

        await _startAssessment(tester, examType);
        await _selectAnswer(tester, 0);
        await tester.tap(find.text('Submit').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit Exam').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Explain This').first);
        await tester.pumpAndSettle();
        expect(find.text('Step-by-Step Explanation'), findsOneWidget);
        expect(find.textContaining('Step 1'), findsOneWidget);
        expect(find.textContaining('Your Answer: Option A'), findsOneWidget);
        expect(find.textContaining('Correct Answer: Option B'), findsOneWidget);
        expect(find.text('Groq AI'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('legacy practice review explains a correct answer',
      (tester) async {
    await _mountStudent(tester);
    final repository = _ExplainThisRepository(grade: _grade(tester));
    final provider = LearningProvider(repository: repository);
    addTearDown(provider.dispose);
    await _mountDashboard(tester, provider);
    await _openMathWorkspace(tester);

    final quizzesTab = find.textContaining('Quizzes (');
    await tester.ensureVisible(quizzesTab);
    await tester.tap(quizzesTab);
    await tester.pumpAndSettle();
    final practiceCard = find.ancestor(
      of: find.text('Additional chapter practice'),
      matching: find.byType(Card),
    );
    final startPractice = find.descendant(
      of: practiceCard,
      matching: find.widgetWithText(FilledButton, 'Start'),
    );
    await tester.ensureVisible(startPractice);
    await tester.tap(startPractice);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Option B').last);
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Exam').last);
    await tester.pumpAndSettle();
    expect(find.text('Your answer: Option B'), findsOneWidget);
    expect(find.text('Explain This'), findsOneWidget);
    await tester.tap(find.text('Explain This'));
    await tester.pumpAndSettle();
    expect(find.text('Step-by-Step Explanation'), findsOneWidget);
    expect(repository.lastStudentChoice, 'B');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offline cached Explain This remains available', (tester) async {
    await _mountStudent(tester);
    final repository = _ExplainThisRepository(grade: _grade(tester));
    repository.primeExplanation('A');
    final provider = LearningProvider(repository: repository);
    addTearDown(provider.dispose);
    await _mountDashboard(tester, provider);
    await _openMathWorkspace(tester);
    await _enableOfflineMode(tester);

    await _startAssessment(tester, 'CHAPTER_QUIZ');
    await _selectAnswer(tester, 0);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Exam').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explain This').first);
    await tester.pumpAndSettle();
    expect(find.text('Step-by-Step Explanation'), findsOneWidget);
    expect(find.text('Saved Offline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offline uncached Explain This offers a clean retry',
      (tester) async {
    await _mountStudent(tester);
    final repository = _ExplainThisRepository(grade: _grade(tester));
    final provider = LearningProvider(repository: repository);
    addTearDown(provider.dispose);
    await _mountDashboard(tester, provider);
    await _openMathWorkspace(tester);
    await _enableOfflineMode(tester);
    await _startAssessment(tester, 'CHAPTER_QUIZ');
    await _selectAnswer(tester, 2);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Exam').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explain This').first);
    await tester.pumpAndSettle();
    expect(find.text('Check Internet Connection'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openMathWorkspace(WidgetTester tester) async {
  if (find
      .byKey(const ValueKey('student-subject-workspace'))
      .evaluate()
      .isEmpty) {
    await tester.tap(find.text('Mathematics').first);
    await tester.pumpAndSettle();
  }
}

Future<void> _enableOfflineMode(WidgetTester tester) async {
  final offlineSwitch = find.descendant(
    of: find.ancestor(
      of: find.text('Offline Mode'),
      matching: find.byType(SwitchListTile),
    ),
    matching: find.byType(Switch),
  );
  await tester.ensureVisible(offlineSwitch);
  await tester.tap(offlineSwitch);
  await tester.pumpAndSettle();
  expect(find.textContaining('Offline Mode is active'), findsOneWidget);
  expect(
      find.byKey(const ValueKey('student-subject-workspace')), findsOneWidget);
}

Future<void> _mountStudent(WidgetTester tester) async {
  final directory = Directory(
    '${Directory.systemTemp.path}\\saamep-explain-this-'
    '${DateTime.now().microsecondsSinceEpoch}',
  )..createSync();
  await tester.runAsync(
    () => initializeDemoPersistence(directoryPath: directory.path),
  );
  addTearDown(() => directory.delete(recursive: true));

  final demoRepository = InMemoryDemoRepository();
  final authRepository = DemoAuthRepository(demoRepository: demoRepository);
  final auth = AuthProvider(
    loginUseCase: LoginUseCase(authRepository),
    registerUserUseCase: RegisterUserUseCase(authRepository),
    recoverPasswordUseCase: RecoverPasswordUseCase(authRepository),
    logoutUseCase: LogoutUseCase(authRepository),
    getCurrentUserUseCase: GetCurrentUserUseCase(authRepository),
    authRepository: authRepository,
    isDemoMode: true,
  )..setSelectedRole(UserRole.student);
  final user = await auth.login();
  expect(user, isNotNull);
  _testAuth = auth;
  addTearDown(auth.dispose);
}

AuthProvider? _testAuth;

int _grade(WidgetTester tester) {
  final gradeSection = _testAuth!.user!.gradeSection!;
  return gradeSection.contains('8') ? 8 : 9;
}

Future<void> _mountDashboard(
  WidgetTester tester,
  LearningProvider provider, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _testAuth!),
        ChangeNotifierProvider<LearningProvider>.value(value: provider),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const LearningDashboardScreen(role: UserRole.student),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _startAssessment(WidgetTester tester, String examType) async {
  final workspace = find.byKey(const ValueKey('student-subject-workspace'));
  if (workspace.evaluate().isEmpty) {
    await tester.tap(find.text('Mathematics').first);
    await tester.pumpAndSettle();
  } else {
    await tester.drag(workspace, const Offset(0, -420));
    await tester.pumpAndSettle();
  }
  expect(find.byType(SegmentedButton<int>), findsOneWidget);
  final tab = find.descendant(
    of: find.byType(SegmentedButton<int>),
    matching: find.textContaining(
      examType == 'PAST_EXAM' ? 'Exams (' : 'Quizzes (',
    ),
  );
  await tester.ensureVisible(tab.last);
  await tester.tap(tab.last);
  await tester.pumpAndSettle();
  expect(
    find.text(examType == 'PAST_EXAM' ? 'Exams' : 'Published quizzes'),
    findsOneWidget,
  );
  final start = find
      .widgetWithText(
        FilledButton,
        examType == 'PAST_EXAM' ? 'Start Exam' : 'Start',
      )
      .first;
  await tester.scrollUntilVisible(
    start,
    240,
    scrollable: find
        .descendant(
          of: workspace,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.drag(workspace, const Offset(0, -280));
  await tester.pumpAndSettle();
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pumpAndSettle();
}

Future<void> _selectAnswer(WidgetTester tester, int index) async {
  final option = ['Option A', 'Option B', 'Option C'][index];
  await tester.tap(find.text(option).last);
  await tester.pump();
}

class _ExplainThisRepository
    implements
        LearningRepository,
        QuizLearningRepository,
        VideoLearningRepository {
  _ExplainThisRepository({required this.grade});

  final int grade;
  final Map<String, ExplanationResult> _cache = {};
  int _resultNumber = 0;
  int _attemptNumber = 0;
  String? lastStudentChoice;
  final String questionId = 'question-id';

  LearningQuiz get _quiz => LearningQuiz(
        id: 'quiz-id',
        subject: 'Mathematics',
        grade: grade,
        title: 'Grade $grade Practice',
        chapter: 'Chapter 1',
        durationMinutes: 5,
        isPublished: true,
        createdAt: DateTime.utc(2025),
      );

  void primeExplanation(String studentChoice) {
    _cache['$questionId|$studentChoice'] = const ExplanationResult(
      explanation: 'Step 1: Previously cached solution.',
      source: 'groq',
      modelUsed: 'llama-3.3-70b-versatile',
    );
  }

  @override
  Future<int> loadAtRiskThreshold() async => 50;

  @override
  Future<List<LearningMaterial>> loadMaterials({
    String? subject,
    String? grade,
    String? chapter,
    String? type,
  }) async =>
      [];

  @override
  Future<List<LearningQuestion>> loadQuestions({
    String? subject,
    String? grade,
    String? chapter,
    bool includeAnswerKey = false,
  }) async =>
      [
        LearningQuestion(
          id: questionId,
          subject: 'Mathematics',
          grade: 'Grade ${this.grade}',
          chapter: 'Chapter 1',
          prompt: 'What is 1 + 1?',
          options: const ['Option A', 'Option B', 'Option C', 'Option D'],
          correctIndex: 1,
          explanation: 'Combine one item with one more item.',
          createdBy: 'teacher-id',
        ),
      ];

  @override
  Future<LearningResult> submitQuiz(QuizSubmission submission) async {
    final answer = submission.answers.single;
    final correct = answer.answerIndex == 1;
    return LearningResult(
      attempt: QuizAttempt(
        id: 'legacy-attempt-${_attemptNumber++}',
        studentUserId: 'student-id',
        subject: submission.subject,
        assessment: submission.assessment,
        score: correct ? 1 : 0,
        total: 1,
        percentage: correct ? 100 : 0,
        answers: submission.answers,
        review: [
          QuizReviewItem(
            questionId: questionId,
            subject: submission.subject,
            chapter: 'Chapter 1',
            prompt: 'What is 1 + 1?',
            options: const ['Option A', 'Option B', 'Option C', 'Option D'],
            correctIndex: 1,
            answerIndex: answer.answerIndex,
            explanation: 'Combine one item with one more item.',
          ),
        ],
        completedAt: DateTime.utc(2025),
        grade: grade,
      ),
    );
  }

  @override
  Future<List<LearningQuiz>> loadQuizzes({
    String? subject,
    int? grade,
    String examType = 'CHAPTER_QUIZ',
  }) async =>
      [
        _quiz,
        LearningQuiz(
          id: 'past-exam-id',
          subject: 'Mathematics',
          grade: this.grade,
          title: 'Grade $this.grade Past Exam',
          chapter: 'Past Exam',
          durationMinutes: 5,
          isPublished: true,
          createdAt: DateTime.utc(2025),
          examType: 'PAST_EXAM',
          examYear: '2015 E.C.',
        ),
      ].where((quiz) => quiz.examType == examType).toList();

  @override
  Future<List<LearningVideo>> loadVideos({String? subject, int? grade}) async =>
      [];

  @override
  Future<List<QuizAttempt>> loadAttempts() async => [];

  @override
  Future<List<LearningStudyPlan>> loadStudyPlans() async => [];

  @override
  Future<List<LearningMaterial>> loadStudentBooks(
    String courseId, {
    String? type,
    String? chapterId,
    String? query,
  }) async =>
      [];

  @override
  Future<List<LearningQuizQuestion>> loadQuizQuestions(
    String quizId, {
    bool includeAnswerKey = false,
  }) async =>
      [
        LearningQuizQuestion(
          id: questionId,
          quizId: quizId,
          prompt: 'What is 1 + 1?',
          options: const ['Option A', 'Option B', 'Option C', 'Option D'],
          correctIndex: 1,
          explanation: 'Combine one item with one more item.',
        ),
      ];

  @override
  Future<LearningQuizResult> submitLearningQuiz(
    String quizId,
    List<LearningQuizAnswer> answers,
  ) async {
    final answer = answers.single.answerIndex;
    return LearningQuizResult(
      id: 'result-${_resultNumber++}',
      quizId: quizId,
      score: answer == 1 ? 1 : 0,
      total: 1,
      percentage: answer == 1 ? 100 : 0,
      submittedAt: DateTime.utc(2025),
      review: [
        LearningQuizReviewItem(
          questionId: questionId,
          prompt: 'What is 1 + 1?',
          options: const ['Option A', 'Option B', 'Option C', 'Option D'],
          correctIndex: 1,
          answerIndex: answer,
          explanation: 'Combine one item with one more item.',
        ),
      ],
    );
  }

  @override
  Future<ExplanationResult> explainLearningQuizQuestion({
    required String questionId,
    required String resultId,
    required String studentChoice,
    bool offlineMode = false,
  }) async {
    final key = '$questionId|$studentChoice';
    final cached = _cache[key];
    if (cached != null) {
      return ExplanationResult(
        explanation: cached.explanation,
        source: 'cached',
        modelUsed: cached.modelUsed,
        cached: true,
      );
    }
    if (offlineMode) throw StateError('Check Internet Connection.');
    final result = ExplanationResult(
      explanation:
          'Step 1: Combine the two quantities. Step 2: Choose Option B.',
      source: 'groq',
      modelUsed: 'llama-3.3-70b-versatile',
    );
    _cache[key] = result;
    return result;
  }

  @override
  Future<ExplanationResult> explainQuestion({
    required String questionId,
    required String attemptId,
    required String studentChoice,
    bool offlineMode = false,
  }) async {
    lastStudentChoice = studentChoice;
    final key = '$questionId|$studentChoice';
    final cached = _cache[key];
    if (cached != null) {
      return ExplanationResult(
        explanation: cached.explanation,
        source: 'cached',
        modelUsed: cached.modelUsed,
        cached: true,
      );
    }
    if (offlineMode) throw StateError('Check Internet Connection.');
    final result = ExplanationResult(
      explanation: 'Step 1: Combine the two quantities. Choose Option B.',
      source: 'groq',
      modelUsed: 'llama-3.3-70b-versatile',
    );
    _cache[key] = result;
    return result;
  }

  @override
  Future<void> syncPendingWrites() async {}

  @override
  Future<void> refresh() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExplanationRemote implements AdminRemoteDataSource {
  int postCount = 0;

  @override
  String? get currentUserId => 'student-uid';

  @override
  Future<Object?> post(String path,
      [Map<String, Object?> body = const {}]) async {
    postCount++;
    expect(path, '/student/questions/question-id/explain');
    expect(body['studentChoice'], 'A');
    return {
      'explanation': 'Step 1: Compare the choices.',
      'source': 'groq',
      'modelUsed': 'llama-3.3-70b-versatile',
      'cached': false,
      'questionText': 'What is 1 + 1?',
      'correctAnswer': 'Option B',
      'studentChoice': 'A',
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ExplanationCache implements LearningLocalCacheDataSource {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
