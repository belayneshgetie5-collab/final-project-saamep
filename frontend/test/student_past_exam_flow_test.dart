import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/learning/grade8_subjects.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/localization/language_selector.dart';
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
import 'package:saamep_frontend/features/demo/presentation/demo_dashboard.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';
import 'package:saamep_frontend/features/learning/presentation/exam_taking_screen.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    for (final language in const ['en', 'am']) {
      testWidgets(
        'subject summary pills select matching sections in $language at $viewport',
        (tester) async {
          await _mountStudent(
            tester,
            viewport,
            showLanguageBar: true,
          );
          if (language == 'am') {
            await tester.tap(find.byKey(const ValueKey('language-dropdown')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('language-option-am')));
            await tester.pumpAndSettle();
          }
          await tester.tap(
            find
                .text(language == 'am' ? 'ሒሳብ' : 'Mathematics')
                .hitTestable()
                .first,
          );
          await tester.pumpAndSettle();

          final expectedLabels = language == 'am'
              ? ['መጻሕፍት', 'ፈተናዎች', 'ፈተናዎች', 'ቪዲዮዎች']
              : ['Books', 'Quizzes', 'Exams (', 'Videos'];
          final sectionFinders = [
            find.byKey(const ValueKey('demo-student-books-search')),
            find.text('Available quizzes'),
            find.byKey(
              const ValueKey('demo-student-exam-year-dropdown'),
            ),
            find.text('Video lessons'),
          ];

          for (var index = 0; index < expectedLabels.length; index++) {
            final pillFinder = find.byKey(
              ValueKey('subject-summary-pill-$index'),
            );
            await tester.ensureVisible(pillFinder);
            final pill = tester.widget<SubjectSummaryPill>(pillFinder);
            expect(pill.label, contains(expectedLabels[index]));
            await tester.tap(pillFinder);
            await tester.pumpAndSettle();

            final tabs = find.byType(SegmentedButton<int>);
            await tester.ensureVisible(tabs);
            expect(
              tester.widget<SegmentedButton<int>>(tabs).selected,
              {index},
            );
            await tester.ensureVisible(pillFinder);
            expect(
              tester.widget<SubjectSummaryPill>(pillFinder).selected,
              isTrue,
            );
            await tester.ensureVisible(sectionFinders[index]);
            expect(sectionFinders[index], findsOneWidget);
            expect(tester.takeException(), isNull);
          }

          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Exam year dropdown and submission work at $viewport',
        (tester) async {
      final harness = await _mountStudent(tester, viewport);
      for (final subject in saamepGrade8Subjects) {
        final exams = harness.repository.pastExams
            .where((exam) => exam.subject == subject && exam.isPublished)
            .toList();
        expect(exams, hasLength(saamepPastExamYears.length));
        expect(
          exams.map((exam) => exam.examYear).toSet(),
          saamepPastExamYears.toSet(),
        );
        for (final exam in exams) {
          expect(exam.durationMinutes, greaterThan(0));
          final questions = harness.repository.questions
              .where((question) => question.quizId == exam.id)
              .toList();
          expect(questions, isNotEmpty);
          for (final question in questions) {
            expect(question.options, hasLength(4));
            expect(question.explanation.trim(), isNotEmpty);
          }
        }
      }

      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();
      final expectedExamCount =
          _subjectExamCount(harness.repository, 'Mathematics');
      final pastExamsTab = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('Exams ($expectedExamCount)'),
      );
      await tester.ensureVisible(pastExamsTab);
      await tester.tap(pastExamsTab);
      await tester.pumpAndSettle();
      final yearDropdown =
          find.byKey(const ValueKey('demo-student-exam-year-dropdown'));
      expect(tester.widget<DropdownButtonFormField<String>>(yearDropdown),
          isA<DropdownButtonFormField<String>>());
      expect(find.text('Exam Year'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.tap(yearDropdown);
      await tester.pumpAndSettle();
      expect(find.text('All Years'), findsNWidgets(2));
      for (final year in saamepPastExamYears) {
        expect(find.text(year), findsOneWidget);
      }
      await tester.tap(find.text('2018 E.C.').last);
      await tester.pumpAndSettle();
      final selectedYearCount = _subjectExamCount(
          harness.repository, 'Mathematics',
          year: '2018 E.C.');
      expect(find.text('Exams ($selectedYearCount)'), findsAtLeastNWidgets(1));
      expect(find.text('Grade 8 Regional Ministry Examination (2018 E.C.)'),
          findsOneWidget);
      expect(find.text('Grade 8 Regional Ministry Examination (2015 E.C.)'),
          findsNothing);

      final startExam = find.text('Start Exam');
      await tester.ensureVisible(startExam);
      await tester.tap(startExam);
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam-countdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('exam-option-0-0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Navigation'), findsOneWidget);
      expect(find.byKey(const ValueKey('exam-navigation-question-4')),
          findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('exam-navigation-question-4')));
      await tester.pumpAndSettle();
      expect(find.text('Question 4 of 4'), findsOneWidget);
      await tester.tap(find.text('Submit').last);
      await tester.pumpAndSettle();
      expect(find.text('0 questions answered • 4 unanswered.'), findsOneWidget);
      await tester.tap(find.text('Submit Exam').last);
      await tester.pumpAndSettle();
      expect(
          find.textContaining(
              'Grade 8 Regional Ministry Examination (2018 E.C.)'),
          findsAtLeastNWidgets(1));
      expect(find.text('At-Risk (< 50%)'), findsOneWidget);
      expect(find.text('Explain This'), findsAtLeastNWidgets(1));
      expect(harness.repository.plansFor('seble'), isNotEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Regional and Mock Exam portal launches full-screen exam at $viewport',
        (tester) async {
      final harness = await _mountStudent(tester, viewport);
      final mathematicsMock = harness.repository.mockExams.singleWhere(
        (exam) =>
            exam.subject == 'Mathematics' &&
            !exam.isComprehensive &&
            exam.examYear == '2018 E.C.',
      );
      expect(
        harness.repository.questions
            .where((question) => question.quizId == mathematicsMock.id),
        isNotEmpty,
      );
      expect(
        harness.repository.verifyExamGateway(
          username: 'seble',
          examId: mathematicsMock.id,
          ethicsCertified: false,
        ),
        isTrue,
      );
      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();
      final expectedExamCount =
          _subjectExamCount(harness.repository, 'Mathematics');
      final pastExamsTab = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('Exams ($expectedExamCount)'),
      );
      await tester.ensureVisible(pastExamsTab);
      await tester.tap(pastExamsTab);
      await tester.pumpAndSettle();
      final portalButton = find.byKey(const ValueKey('mock-exam-portal-open'));
      await tester.ensureVisible(portalButton);
      await tester.tap(portalButton);
      await tester.pumpAndSettle();

      expect(find.text('Mock Exam'), findsOneWidget);
      expect(find.text('Regional Exam'), findsOneWidget);
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      final startMath = find.byKey(const ValueKey('mock-start-MATH-08'));
      final mockListScrollable = find.descendant(
        of: find.byKey(const ValueKey('mock-exam-list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        startMath,
        250,
        scrollable: mockListScrollable.first,
      );
      expect(tester.widget<FilledButton>(startMath).onPressed, isNotNull);
      tester.widget<FilledButton>(startMath).onPressed!.call();
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 4'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Navigation'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('exam-navigation-question-4')));
      await tester.pumpAndSettle();
      expect(find.text('Question 4 of 4'), findsOneWidget);
      await tester.tap(find.text('Submit').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Exam').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Official Regional Timed Mock Exam'),
          findsAtLeastNWidgets(1));
      expect(find.text('At-Risk (< 50%)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Exam navigation and manual submit are responsive at $viewport',
        (tester) async {
      var submitted = false;
      var receivedAnswers = <int>[];
      await _mountRunner(
        tester,
        viewport,
        durationMinutes: 5,
        onSubmit: (answers) async {
          receivedAnswers = answers;
          submitted = true;
          return 'submitted';
        },
      );
      await tester.tap(find.text('Open exam'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exam-option-0-1')));
      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('exam-navigation-question-3')));
      await tester.pumpAndSettle();
      expect(find.text('Question 3 of 4'), findsOneWidget);
      await tester.tap(find.text('Submit').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Exam').last);
      await tester.pumpAndSettle();
      expect(submitted, isTrue);
      expect(receivedAnswers[0], 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '60-question navigation is bilingual and responsive at $viewport',
        (tester) async {
      final language = await _mountRunner(
        tester,
        viewport,
        durationMinutes: 10,
        questionCount: 60,
        onSubmit: (_) async => 'submitted',
      );
      await tester.tap(find.text('Open exam'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exam-option-0-1')));
      await tester
          .tap(find.byKey(const ValueKey('exam-next-or-submit-button')));
      await tester.pumpAndSettle();
      expect(find.text('Question 2 of 60'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Navigation'), findsOneWidget);
      expect(find.text('1 of 60 answered'), findsOneWidget);
      expect(find.text('Answered'), findsOneWidget);
      expect(find.text('Unanswered'), findsOneWidget);
      final question60 =
          find.byKey(const ValueKey('exam-navigation-question-60'));
      expect(
        question60,
        viewport.width < 600 ? findsOneWidget : findsNothing,
      );

      final answeredTile = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('exam-navigation-question-1')),
      );
      expect(
        answeredTile.style?.backgroundColor?.resolve({}),
        const Color(0xFFE8F7F1),
      );
      expect(
        answeredTile.style?.side?.resolve({})?.color,
        const Color(0xFF10B981),
      );
      final currentTile = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('exam-navigation-question-2')),
      );
      expect(
        currentTile.style?.side?.resolve({})?.color,
        const Color(0xFF1D63ED),
      );
      expect(currentTile.style?.side?.resolve({})?.width, 2);
      final unansweredTile = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('exam-navigation-question-3')),
      );
      expect(
        unansweredTile.style?.side?.resolve({})?.color,
        const Color(0xFFE2E8F0),
      );

      await tester.tap(
        find.byKey(const ValueKey('exam-navigation-close-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('የፈተና ሰሌዳ'), findsOneWidget);
      expect(find.text('ከ 60 ውስጥ 1 ተመልሷል'), findsOneWidget);
      expect(find.text('የተመለሰ'), findsOneWidget);
      expect(find.text('ያልተመለሰ'), findsOneWidget);
      expect(language.languageCode, 'am');

      await tester.tap(
        find.byKey(const ValueKey('exam-navigation-close-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Navigation'), findsOneWidget);

      final gridScrollable = find
          .descendant(
            of: find.byKey(const ValueKey('exam-navigation-question-grid')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        question60,
        180,
        scrollable: gridScrollable,
      );
      expect(question60, findsOneWidget);
      final question24 =
          find.byKey(const ValueKey('exam-navigation-question-24'));
      await tester.scrollUntilVisible(
        question24,
        -180,
        scrollable: gridScrollable,
      );
      await tester.tap(question24);
      await tester.pumpAndSettle();
      expect(find.text('Question 24 of 60'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exam-navigation-button')));
      await tester.pumpAndSettle();
      expect(find.text('Exam Navigation'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('exam-navigation-close-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Question 24 of 60'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Subject Exams count, links, and Amharic labels at $viewport',
        (tester) async {
      final harness =
          await _mountStudent(tester, viewport, showLanguageBar: true);
      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();

      final expectedExamCount =
          _subjectExamCount(harness.repository, 'Mathematics');
      final englishExams = find.text('Exams ($expectedExamCount)');
      expect(englishExams, findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();

      final amharicExams = find.text('ፈተናዎች ($expectedExamCount)');
      expect(amharicExams, findsNWidgets(2));
      final examsTab = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: amharicExams,
      );
      await tester.ensureVisible(examsTab);
      await tester.tap(examsTab);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('mock-exam-portal-open')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('regional-exam-portal-open')),
        findsOneWidget,
      );

      expect(find.text('የሙከራ ፈተና'), findsOneWidget);
      expect(find.text('ክልላዊ ፈተና'), findsOneWidget);
      final yearDropdown =
          find.byKey(const ValueKey('demo-student-exam-year-dropdown'));
      expect(yearDropdown, findsOneWidget);
      expect(find.text('የፈተና ዓመት'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.tap(yearDropdown);
      await tester.pumpAndSettle();
      expect(find.text('ሁሉም ዓመታት'), findsNWidgets(2));
      for (final year in saamepPastExamYears) {
        expect(find.text(year.replaceAll('E.C.', 'ዓ.ም.')), findsOneWidget);
      }
      await tester.tap(find.text('2018 ዓ.ም.').last);
      await tester.pumpAndSettle();
      final filteredExamCount = _subjectExamCount(
        harness.repository,
        'Mathematics',
        year: '2018 E.C.',
      );
      expect(find.text('ፈተናዎች ($filteredExamCount)'), findsAtLeastNWidgets(1));
      expect(
        find.text('8ኛ ክፍል የክልል ሚኒስቴር ፈተና (2018 ዓ.ም.)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('8ኛ ክፍል የክልል ሚኒስቴር ፈተና (2015 ዓ.ም.)'),
        findsNothing,
      );
      await tester.tap(yearDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ሁሉም ዓመታት').last);
      await tester.pumpAndSettle();
      for (final englishLeak in [
        'Past Exams',
        'Regional & Mock Exams',
        'Not attempted',
        'Attempted ',
        'Retake Exam',
        'Recent assessment results',
        'Grade 8 Ministry Practice',
        'your latest score is below the school threshold. Check your Study Plan for revision guidance.',
        ' mins',
        ' correct',
      ]) {
        expect(find.textContaining(englishLeak), findsNothing);
      }

      await tester.tap(find.byKey(const ValueKey('mock-exam-portal-open')));
      await tester.pumpAndSettle();
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      expect(find.text('የሙከራ ፈተና'), findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('exam-portal-back')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('regional-exam-portal-open')));
      await tester.pumpAndSettle();
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
      expect(find.text('ክልላዊ ፈተና'), findsOneWidget);
      expect(find.byIcon(Icons.workspace_premium_outlined), findsWidgets);
      final regionalUnlock =
          find.byKey(const ValueKey('regional-unlock-MATH-08'));
      final regionalListScrollable = find.descendant(
        of: find.byKey(const ValueKey('regional-exam-list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        regionalUnlock,
        250,
        scrollable: regionalListScrollable.first,
      );
      final unlockAction =
          tester.widget<OutlinedButton>(regionalUnlock).onPressed;
      expect(unlockAction, isNotNull);
      unlockAction!();
      await tester.pumpAndSettle();
      expect(find.text('የሚኒስቴር ፈተና ደህንነት መግቢያ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Student Analytics uses Exams labels at $viewport',
        (tester) async {
      final harness =
          await _mountStudent(tester, viewport, showLanguageBar: true);
      await tester.tap(find.text('Analytics').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'Exams'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Past Exams'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'ፈተናዎች'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'ያለፉ ፈተናዎች'), findsNothing);
      expect(tester.takeException(), isNull);
      expect(harness.language.languageCode, 'am');
    });
  }

  test('Grade Practice Exam titles are normalized in both locales', () {
    const english = AppLocalizations('en');
    const amharic = AppLocalizations('am');
    expect(
      english.text('Grade Practice Exam (2016 E.C.)'),
      'Grade 8 Practice Exam (2016 E.C.)',
    );
    expect(
      amharic.text('Grade Practice Exam (2016 E.C.)'),
      'የ8ኛ ክፍል ልምምድ ፈተና (2016 ዓ.ም.)',
    );
  });

  testWidgets('Timer reaching zero auto-submits the exam', (tester) async {
    var submitted = false;
    await _mountRunner(
      tester,
      const Size(1280, 800),
      durationMinutes: 1,
      onSubmit: (_) async {
        submitted = true;
        return 'submitted';
      },
    );
    await tester.tap(find.text('Open exam'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(submitted, isTrue);
    expect(tester.takeException(), isNull);
  });
}

Future<_StudentHarness> _mountStudent(
  WidgetTester tester,
  Size viewport, {
  bool showLanguageBar = false,
}) async {
  final directory = Directory(
    '${Directory.systemTemp.path}\\saamep-past-exams-'
    '${DateTime.now().microsecondsSinceEpoch}',
  )..createSync();
  await tester.runAsync(
    () => initializeDemoPersistence(directoryPath: directory.path),
  );
  addTearDown(() => directory.delete(recursive: true));
  _setViewport(tester, viewport);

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
  final provider = DemoProvider(repository: repository);
  final language = LanguageController(store: _MemoryLanguageStore());
  addTearDown(auth.dispose);
  addTearDown(provider.dispose);
  addTearDown(language.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<DemoProvider?>.value(value: provider),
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
              if (showLanguageBar) const GlobalLanguageBar(),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          ),
          home: const DemoActorDashboard(role: UserRole.student),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _StudentHarness(repository, language);
}

Future<LanguageController> _mountRunner(
  WidgetTester tester,
  Size viewport, {
  required int durationMinutes,
  required Future<String> Function(List<int> answers) onSubmit,
  int questionCount = 4,
}) async {
  _setViewport(tester, viewport);
  final language = LanguageController(store: _MemoryLanguageStore());
  addTearDown(language.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<LanguageController>.value(
      value: language,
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    showDialog<String>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => ExamTakingScreen<String>(
                        title: 'Grade 8 Past Exam',
                        durationMinutes: durationMinutes,
                        questions: List.generate(
                          questionCount,
                          (index) => ExamQuestionDisplay(
                            prompt: 'Question ${index + 1}?',
                            options: const ['A', 'B', 'C', 'D'],
                          ),
                        ),
                        onSubmit: onSubmit,
                      ),
                    );
                  },
                  child: const Text('Open exam'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return language;
}

void _setViewport(WidgetTester tester, Size viewport) {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _StudentHarness {
  const _StudentHarness(this.repository, this.language);

  final InMemoryDemoRepository repository;
  final LanguageController language;
}

int _subjectExamCount(
  InMemoryDemoRepository repository,
  String subject, {
  String? year,
}) {
  final quizzes = repository.pastExams.where((exam) =>
      exam.subject == subject &&
      exam.isPublished &&
      exam.grade == 'Grade 8' &&
      saamepPastExamYears.contains(exam.examYear) &&
      (year == null || exam.examYear == year));
  final papers = repository.materials.where((material) =>
      material.subject == subject &&
      material.kind == 'past_exam' &&
      material.grade == 'Grade 8' &&
      saamepPastExamYears.contains(material.examYear ?? material.chapter) &&
      (year == null || (material.examYear ?? material.chapter) == year));
  return quizzes.length + papers.length;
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
