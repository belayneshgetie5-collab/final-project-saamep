import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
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
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';
import 'package:saamep_frontend/features/demo/presentation/demo_dashboard.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Grade 8 study plan roadmap and progress at $viewport',
        (tester) async {
      final harness = await _mountStudyPlan(tester, viewport);
      final plan = harness.repository.plansFor('seble').single;
      expect(plan.durationDays, 7);
      expect(plan.dailyTasks.toSet(), hasLength(7));
      expect(plan.dailyTasks.join(' '), contains('Textbook'));
      expect(plan.dailyTasks.join(' '), contains('Video Lesson'));
      expect(plan.dailyTasks.join(' '), contains('Mistake Review'));
      expect(plan.dailyTasks.last, contains('Retake Checkpoint'));

      await tester.tap(find.text('Study Plan').last);
      await tester.pumpAndSettle();
      expect(find.text('Adaptive Study Plan'), findsOneWidget);
      expect(find.text('Grade 8 • MAU Community School'), findsOneWidget);
      expect(find.text('Active Plans (1)'), findsOneWidget);
      expect(find.text('Auto-Generated (<50%)'), findsOneWidget);
      expect(find.textContaining('Triggered by 0% in'), findsOneWidget);

      final planTitle = find.text('7-day Mathematics study plan');
      await tester.ensureVisible(planTitle);
      await tester.tap(planTitle);
      await tester.pumpAndSettle();
      expect(find.text('0 / 7 days • 0%'), findsOneWidget);
      expect(find.textContaining('Concept & Textbook Study'),
          findsAtLeastNWidgets(1));

      final firstDayCheckbox = find.byType(Checkbox).first;
      await tester.ensureVisible(firstDayCheckbox);
      await tester.tap(firstDayCheckbox);
      await tester.pumpAndSettle();
      expect(find.text('1 / 7 days • 14%'), findsOneWidget);
      expect(harness.repository.plansFor('seble').single.completedDayCount, 1);

      final bookAction = find.widgetWithText(OutlinedButton, 'Open Book').first;
      await tester.ensureVisible(bookAction);
      expect(tester.widget<OutlinedButton>(bookAction).onPressed, isNotNull);
      await tester.tap(bookAction);
      await tester.pumpAndSettle();
      expect(
          find.text('Chapter notes for study plans'), findsAtLeastNWidgets(1));
      await tester.tap(find.byTooltip('Close reader'));
      await tester.pumpAndSettle();

      final videoAction =
          find.widgetWithText(OutlinedButton, 'Watch Video').first;
      await tester.ensureVisible(videoAction);
      expect(tester.widget<OutlinedButton>(videoAction).onPressed, isNotNull);
      await tester.tap(videoAction);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final reviewAction =
          find.widgetWithText(OutlinedButton, 'Review & Explain').first;
      await tester.ensureVisible(reviewAction);
      await tester.tap(reviewAction);
      await tester.pumpAndSettle();
      expect(find.textContaining('Result Review:'), findsOneWidget);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }

  test('scores below 50 create distinct 3-day and 7-day plans', () async {
    final directory =
        await Directory.systemTemp.createTemp('saamep-study-plan-data-');
    await initializeDemoPersistence(directoryPath: directory.path);
    addTearDown(() => directory.delete(recursive: true));
    final repository = InMemoryDemoRepository();
    final quiz = repository.quizzes.firstWhere(
      (item) => item.subject == 'Mathematics',
    );
    final questions = repository.questions
        .where((question) => question.quizId == quiz.id)
        .toList();

    repository.submitQuiz(
      username: 'seble',
      subject: quiz.subject,
      answers: [
        for (final question in questions)
          (question.correctIndex + 1) % question.options.length,
      ],
      quizId: quiz.id,
    );
    final zeroPlan = repository.plansFor('seble').last;
    expect(zeroPlan.durationDays, 7);
    expect(zeroPlan.triggerScore, 0);
    expect(zeroPlan.assignedByTeacher, isFalse);
    expect(zeroPlan.dailyTasks.toSet(), hasLength(7));

    const thresholdQuizId = 'study-plan-threshold-quiz';
    repository.addQuiz(
      DemoQuiz(
        id: thresholdQuizId,
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Threshold practice',
        chapter: 'Chapter 2',
        durationMinutes: 10,
        isPublished: false,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
      ),
    );
    for (var index = 0; index < 11; index++) {
      repository.addQuestion(
        DemoQuestion(
          id: 'threshold-question-$index',
          subject: 'Mathematics',
          grade: 'Grade 8',
          chapter: 'Chapter 2',
          prompt: 'Question $index',
          options: const ['A', 'B', 'C', 'D'],
          correctIndex: 1,
          explanation: 'Reasoning $index',
          quizId: thresholdQuizId,
        ),
      );
    }
    repository.updateQuiz(
      DemoQuiz(
        id: thresholdQuizId,
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Threshold practice',
        chapter: 'Chapter 2',
        durationMinutes: 10,
        isPublished: true,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
      ),
    );
    repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: [
        for (var index = 0; index < 11; index++) index < 4 ? 1 : 0,
      ],
      quizId: thresholdQuizId,
    );
    final shortPlan = repository.plansFor('seble').last;
    expect(shortPlan.durationDays, 3);
    expect(shortPlan.triggerScore, inInclusiveRange(35, 49));
    expect(shortPlan.dailyTasks.toSet(), hasLength(3));
  });
}

Future<_StudyPlanHarness> _mountStudyPlan(
  WidgetTester tester,
  Size viewport,
) async {
  final directory = Directory(
    '${Directory.systemTemp.path}\\saamep-study-plan-'
    '${DateTime.now().microsecondsSinceEpoch}',
  )..createSync();
  await tester.runAsync(
    () => initializeDemoPersistence(directoryPath: directory.path),
  );
  addTearDown(() => directory.delete(recursive: true));
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repository = InMemoryDemoRepository();
  final quiz = repository.quizzes.firstWhere(
    (item) =>
        item.subject == 'Mathematics' && item.chapter.startsWith('Chapter 1'),
  );
  final questions = repository.questions
      .where((question) => question.quizId == quiz.id)
      .toList(growable: false);
  repository.addMaterial(
    DemoMaterial(
      id: 'study-plan-book',
      subject: quiz.subject,
      grade: 'Grade 8',
      chapter: quiz.chapter,
      title: 'Chapter notes for study plans',
      kind: 'Textbook',
      content: 'Chapter concepts and worked examples.',
    ),
  );
  repository.addMaterial(
    DemoMaterial(
      id: 'study-plan-video',
      subject: quiz.subject,
      grade: 'Grade 8',
      chapter: quiz.chapter,
      title: 'Chapter video lesson',
      kind: 'YouTube Lesson',
      content: 'https://youtu.be/dQw4w9WgXcQ',
      sourceType: 'link',
    ),
  );
  repository.submitQuiz(
    username: 'seble',
    subject: quiz.subject,
    answers: List.filled(questions.length, -1),
    quizId: quiz.id,
  );

  final authRepository = DemoAuthRepository(demoRepository: repository);
  final auth = AuthProvider(
    loginUseCase: LoginUseCase(authRepository),
    registerUserUseCase: RegisterUserUseCase(authRepository),
    recoverPasswordUseCase: RecoverPasswordUseCase(authRepository),
    logoutUseCase: LogoutUseCase(authRepository),
    getCurrentUserUseCase: GetCurrentUserUseCase(authRepository),
    authRepository: authRepository,
    isDemoMode: true,
  )..setSelectedRole(UserRole.student);
  expect(await auth.login(), isNotNull);
  final provider = DemoProvider(repository: repository);
  addTearDown(auth.dispose);
  addTearDown(provider.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<DemoProvider?>.value(value: provider),
      ],
      child: const MaterialApp(
        home: DemoActorDashboard(role: UserRole.student),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _StudyPlanHarness(repository);
}

class _StudyPlanHarness {
  const _StudyPlanHarness(this.repository);

  final InMemoryDemoRepository repository;
}
