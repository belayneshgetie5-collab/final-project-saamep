import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/theme/app_theme.dart';
import 'package:saamep_frontend/core/widgets/subject_summary_pill.dart';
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
import 'package:saamep_frontend/features/learning/domain/regional_results.dart';
import 'package:saamep_frontend/features/learning/presentation/learning_dashboard.dart';
import 'package:saamep_frontend/features/learning/presentation/providers/learning_provider.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets(
        'Live Student dashboard is grade-scoped and responsive at $viewport',
        (tester) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final directory = Directory(
        '${Directory.systemTemp.path}\\saamep-live-student-'
        '${DateTime.now().microsecondsSinceEpoch}',
      )..createSync();
      await tester.runAsync(
        () => initializeDemoPersistence(directoryPath: directory.path),
      );
      addTearDown(() => directory.delete(recursive: true));

      final demoRepository = InMemoryDemoRepository();
      final authRepository = DemoAuthRepository(
        demoRepository: demoRepository,
      );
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
      expect(user!.gradeSection, isNotNull);
      final grade = user.gradeSection?.contains('8') == true ? 8 : 9;

      final repository = _StudentLearningRepository();
      final provider = LearningProvider(repository: repository);
      addTearDown(auth.dispose);
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<LearningProvider>.value(value: provider),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const LearningDashboardScreen(role: UserRole.student),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Grade $grade Number Systems'), findsNothing);

      final pointer = TestPointer(7, PointerDeviceKind.mouse);
      final mathCard = find
          .ancestor(
            of: find.text('Mathematics').first,
            matching: find.byType(Card),
          )
          .first;
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(mathCard)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Mathematics').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(repository.bookRequests, contains('Mathematics'));
      expect(
        find.text('No books match your search and category filters.'),
        findsNothing,
      );
      for (var tab = 1; tab < 4; tab++) {
        final pill = find.byKey(ValueKey('subject-summary-pill-$tab'));
        await tester.ensureVisible(pill);
        await tester.tap(pill);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SegmentedButton<int>>(
                find.byType(SegmentedButton<int>),
              )
              .selected,
          {tab},
        );
        expect(tester.takeException(), isNull);
      }
      final booksPill = find.byKey(const ValueKey('subject-summary-pill-0'));
      await tester.ensureVisible(booksPill);
      await tester.tap(booksPill);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SubjectSummaryPill>(booksPill).selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);

      final expectedBook = 'Grade $grade Number Systems';
      final otherGrade = grade == 8 ? 9 : 8;
      final expectedBookCard =
          find.byKey(ValueKey('student-book-card-book-grade-$grade'));
      final dashboardScrollable = find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        expectedBookCard,
        280,
        scrollable: dashboardScrollable.first,
      );
      await tester.pumpAndSettle();
      expect(find.text(expectedBook), findsOneWidget);
      expect(find.text('Grade $otherGrade Number Systems'), findsNothing);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(expectedBookCard)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(ValueKey('student-book-open-book-grade-$grade')),
      );
      await tester.pumpAndSettle();
      expect(find.text(expectedBook), findsOneWidget);
      expect(find.text('Chapter 1: Foundations'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
      final nextChapter = find.text('Next Chapter');
      await tester.ensureVisible(nextChapter);
      await tester.tap(nextChapter);
      await tester.pumpAndSettle();
      expect(find.text('Chapter 2: Worked example'), findsAtLeastNWidgets(1));
      expect(repository.lastChapterIndex, 1);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close reader'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final quizTab = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.textContaining('Quizzes ('),
      );
      await tester.tap(quizTab);
      await tester.pumpAndSettle();
      final expectedQuizTitle = 'Grade $grade practice';
      final otherQuizTitle = 'Grade $otherGrade practice';
      await tester.scrollUntilVisible(
        find.text(expectedQuizTitle),
        260,
        scrollable: dashboardScrollable.first,
      );
      expect(find.text(expectedQuizTitle), findsOneWidget);
      expect(find.text(otherQuizTitle), findsNothing);
      if (grade == 8) {
        await tester.tap(find.byIcon(Icons.workspace_premium_outlined).last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('student-regional-results-view')),
          findsOneWidget,
        );
        expect(find.text('80.0%'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      }
      expect(tester.takeException(), isNull);
    });
  }
}

class _StudentLearningRepository
    implements
        LearningRepository,
        QuizLearningRepository,
        VideoLearningRepository,
        StudentRegionalResultsRepository {
  final List<LearningMaterial> _books = [
    _book(7),
    _book(8),
  ];
  final List<String> bookRequests = [];
  final Set<String> _offlineBooks = {};
  int? lastChapterIndex;

  @override
  Future<StudentRegionalResults> loadStudentRegionalResults() async =>
      const StudentRegionalResults(
        fullName: 'Student Results Fixture',
        username: 'student8',
        school: 'MAU Community School',
        published: [
          PublishedRegionalResult(
            subject: 'Mathematics',
            examYear: '2019 E.C.',
            score: 80,
            totalQuestions: 100,
            percentage: 80,
            status: 'published',
          ),
        ],
      );

  @override
  Future<StudentRegionalResults> loadParentRegionalResults(
    String studentId,
  ) async =>
      loadStudentRegionalResults();

  @override
  Future<void> submitRegionalExam(
    String examId,
    String sessionToken,
    List<Map<String, Object?>> answers,
  ) async {}

  @override
  Future<int> loadAtRiskThreshold() async => 50;

  @override
  Future<List<LearningMaterial>> loadMaterials({
    String? subject,
    String? grade,
    String? chapter,
    String? type,
  }) async =>
      _books;

  @override
  Future<List<LearningQuestion>> loadQuestions({
    String? subject,
    String? grade,
    String? chapter,
    bool includeAnswerKey = false,
  }) async =>
      [];

  @override
  Future<List<LearningQuiz>> loadQuizzes({
    String? subject,
    int? grade,
    String examType = 'CHAPTER_QUIZ',
  }) async =>
      [
        _quiz(7),
        _quiz(8),
      ].where((quiz) => quiz.examType == examType).toList();

  @override
  Future<List<LearningVideo>> loadVideos({String? subject, int? grade}) async =>
      [];

  @override
  Future<List<QuizAttempt>> loadAttempts() async => [];

  @override
  Future<List<LearningStudyPlan>> loadStudyPlans() async => [];

  @override
  Future<void> syncPendingWrites() async {}

  @override
  Future<List<LearningMaterial>> loadStudentBooks(
    String courseId, {
    String? type,
    String? chapterId,
    String? query,
  }) async {
    bookRequests.add(courseId);
    return _books.where((book) => book.subject == courseId).toList();
  }

  @override
  Future<LearningMaterial> loadStudentBook(String materialId) async =>
      _books.singleWhere((book) => book.id == materialId);

  @override
  Future<bool> isStudentBookOffline(String materialId) async =>
      _offlineBooks.contains(materialId);

  @override
  Future<void> saveStudentBookOffline(LearningMaterial material) async {
    _offlineBooks.add(material.id);
  }

  @override
  Future<void> removeStudentBookOffline(String materialId) async {
    _offlineBooks.remove(materialId);
  }

  @override
  Future<void> updateStudentBookProgress({
    required String materialId,
    required int lastChapterIndex,
    required double progressPercent,
  }) async {
    this.lastChapterIndex = lastChapterIndex;
  }

  @override
  Future<void> refresh() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  static LearningMaterial _book(int grade) => LearningMaterial(
        id: 'book-grade-$grade',
        title: 'Grade $grade Number Systems',
        type: 'Textbook',
        subject: 'Mathematics',
        grade: 'Grade $grade',
        chapter: 'Chapter 1',
        content: null,
        filePath: null,
        videoUrl: null,
        createdBy: 'teacher',
        createdAt: DateTime.utc(2025),
        updatedAt: DateTime.utc(2025),
        materialType: 'textbook',
        fileFormat: 'text',
        contentJson: {
          'chapters': [
            {
              'title': 'Chapter 1: Foundations',
              'sections': [
                {'heading': 'Whole numbers', 'body': 'A whole number.'},
              ],
            },
            {
              'title': 'Chapter 2: Worked example',
              'sections': [
                {'heading': 'Example', 'body': 'A worked example.'},
              ],
            },
          ],
        },
      );

  static LearningQuiz _quiz(int grade) => LearningQuiz(
        id: 'quiz-grade-$grade',
        subject: 'Mathematics',
        grade: grade,
        title: 'Grade $grade practice',
        chapter: 'Chapter 1',
        durationMinutes: 5,
        isPublished: true,
        createdAt: DateTime.utc(2025),
      );
}
