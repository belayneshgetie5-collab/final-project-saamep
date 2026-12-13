import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/localization/language_selector.dart';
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
import 'package:saamep_frontend/features/demo/presentation/demo_dashboard.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets(
        'Student Analytics and Study Plan switch languages at $viewport',
        (tester) async {
      await _mountAnalytics(tester, viewport);
      await _openAnalytics(tester);
      expect(find.text('Academic Performance & Analytics'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();
      expect(find.text('የትምህርት ውጤትና ትንታኔ'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('የጥናት ዕቅድ').last);
      await tester.pumpAndSettle();
      expect(find.text('የጥናት ዕቅድ'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-en')));
      await tester.pumpAndSettle();
      expect(find.text('Study Plan').hitTestable(), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Grade 8 analytics empty state is responsive at $viewport',
        (tester) async {
      final harness = await _mountAnalytics(tester, viewport);
      await _openAnalytics(tester);

      expect(find.text('Academic Performance & Analytics'), findsOneWidget);
      expect(find.text('Grade 8 • MAU Community School'), findsOneWidget);
      expect(find.text('All Assessments'), findsOneWidget);
      expect(find.text('Chapter Quizzes'), findsOneWidget);
      expect(find.text('Exams'), findsOneWidget);
      expect(
        tester
            .getSize(find.byKey(
              const ValueKey('demo-student-analytics-content'),
            ))
            .width,
        lessThanOrEqualTo(1120),
      );
      final analyticsScroll = find
          .descendant(
            of: find.byKey(const ValueKey('demo-student-analytics-content')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Subject Performance'),
        180,
        scrollable: analyticsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Subject Performance'), findsOneWidget);
      expect(find.text('Mastery Breakdown & Score Trend'), findsOneWidget);
      expect(find.text('0%'), findsAtLeastNWidgets(6));
      expect(find.text('35%'), findsNothing);
      expect(harness.repository.masteryFor('seble', 'English'), 0);
      expect(tester.takeException(), isNull);

      final mathTile = find.byKey(
        const ValueKey('demo-mastery-subject-Mathematics'),
      );
      await tester.scrollUntilVisible(
        mathTile,
        180,
        scrollable: analyticsScroll,
      );
      await tester.tap(mathTile);
      await tester.pumpAndSettle();
      expect(find.text('No chapters attempted yet.'), findsOneWidget);
      expect(find.text('Not Started'), findsAtLeastNWidgets(1));
      expect(
        tester.widget<Text>(find.text('Not Started').first).style?.color,
        const Color(0xFF98A2B3),
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Recorded results drive analytics actions at $viewport',
        (tester) async {
      final harness = await _mountAnalytics(tester, viewport);
      _submitResult(harness.repository, 'Mathematics', correctCount: 0);
      _submitResult(harness.repository, 'English', correctCount: 2);
      _submitResult(harness.repository, 'General Science', correctCount: 4);
      await _openAnalytics(tester);
      expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1));
      final analyticsScroll = find
          .descendant(
            of: find.byKey(const ValueKey('demo-student-analytics-content')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Subject Performance'),
        180,
        scrollable: analyticsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Subject Performance'), findsOneWidget);
      expect(find.text('Mastery Breakdown & Score Trend'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('demo-analytics-score-trend')),
        findsOneWidget,
      );

      final mathTile = find.byKey(
        const ValueKey('demo-mastery-subject-Mathematics'),
      );
      await tester.scrollUntilVisible(
        mathTile,
        180,
        scrollable: analyticsScroll,
      );
      await tester.tap(mathTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('Chapter 1: Foundations'), findsOneWidget);

      final resultsHeading = find.text('Actionable Recent Results');
      await tester.scrollUntilVisible(
        resultsHeading,
        180,
        scrollable: analyticsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('0/4 • 0%'), findsAtLeastNWidgets(1));
      expect(find.text('At-Risk'), findsAtLeastNWidgets(1));
      expect(find.text('Good'), findsAtLeastNWidgets(1));
      expect(find.text('Excellent'), findsAtLeastNWidgets(1));
      final visibleStatusLabels = tester
          .widgetList<Text>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  ['At-Risk', 'Good', 'Excellent'].contains(widget.data),
            ),
          )
          .toList();
      expect(
        visibleStatusLabels.any(
          (label) =>
              label.data == 'At-Risk' &&
              label.style?.color == const Color(0xFFDC2626),
        ),
        isTrue,
      );
      expect(
        visibleStatusLabels.any(
          (label) =>
              label.data == 'Good' &&
              label.style?.color == const Color(0xFFD97706),
        ),
        isTrue,
      );
      expect(
        visibleStatusLabels.any(
          (label) =>
              label.data == 'Excellent' &&
              label.style?.color == const Color(0xFF15803D),
        ),
        isTrue,
      );
      final reviewButton = find
          .widgetWithText(
            OutlinedButton,
            'Review & Explain',
          )
          .first;
      await tester.ensureVisible(reviewButton);
      await tester.tap(reviewButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('Result Review:'), findsOneWidget);
      final explainButton =
          find.widgetWithText(TextButton, 'Explain This').first;
      await tester.ensureVisible(explainButton);
      await tester.tap(explainButton);
      await tester.pumpAndSettle();
      expect(find.text('Explain This'), findsAtLeastNWidgets(2));
      expect(find.textContaining('1. Read the question'), findsOneWidget);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();

      final studyPlanButton =
          find.widgetWithText(FilledButton, 'Study Plan').first;
      await tester.ensureVisible(studyPlanButton);
      await tester.tap(studyPlanButton);
      await tester.pumpAndSettle();
      expect(find.text('7-day Mathematics study plan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

void _submitResult(
  InMemoryDemoRepository repository,
  String subject, {
  required int correctCount,
}) {
  final quiz = repository.quizzes.firstWhere(
    (item) => item.subject == subject && item.chapter.startsWith('Chapter 1'),
  );
  final questions = repository.questions
      .where((question) => question.quizId == quiz.id)
      .toList(growable: false);
  final answers = [
    for (var index = 0; index < questions.length; index++)
      index < correctCount
          ? questions[index].correctIndex
          : (questions[index].correctIndex + 1) %
              questions[index].options.length,
  ];
  repository.submitQuiz(
    username: 'seble',
    subject: subject,
    answers: answers,
    quizId: quiz.id,
  );
}

Future<_AnalyticsHarness> _mountAnalytics(
  WidgetTester tester,
  Size viewport,
) async {
  final directory = Directory(
    '${Directory.systemTemp.path}\\saamep-student-analytics-'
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

  final demoProvider = DemoProvider(repository: repository);
  final language = LanguageController(store: _MemoryLanguageStore());
  addTearDown(auth.dispose);
  addTearDown(demoProvider.dispose);
  addTearDown(language.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<DemoProvider?>.value(value: demoProvider),
        ChangeNotifierProvider<LanguageController>.value(value: language),
      ],
      child: Consumer<LanguageController>(
        builder: (context, controller, _) => MaterialApp(
          locale: Locale(controller.languageCode),
          supportedLocales: const [Locale('en'), Locale('am')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => Column(
            children: [
              const GlobalLanguageBar(),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          ),
          home: const DemoActorDashboard(role: UserRole.student),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _AnalyticsHarness(repository);
}

Future<void> _openAnalytics(WidgetTester tester) async {
  await tester.tap(find.text('Analytics').last);
  await tester.pumpAndSettle();
}

class _AnalyticsHarness {
  const _AnalyticsHarness(this.repository);

  final InMemoryDemoRepository repository;
}

class _MemoryLanguageStore implements LanguagePreferenceStore {
  String? _languageCode;

  @override
  Future<String?> readLanguage() async => _languageCode;

  @override
  Future<void> writeLanguage(String languageCode) async {
    _languageCode = languageCode;
  }
}
