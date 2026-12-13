import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/localization/language_selector.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/learning/domain/learning_entities.dart';
import 'package:saamep_frontend/features/learning/presentation/regional_mock_exam_portal.dart';

const _subjects = [
  'Mathematics',
  'English',
  'General Science',
  'ሕብረተሰብ',
  'Citizenship',
  'አማርኛ',
];

const _years = [
  '2015 E.C.',
  '2016 E.C.',
  '2017 E.C.',
  '2018 E.C.',
  '2019 E.C.',
];

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Exam Portal language dropdown rerenders at $viewport',
        (tester) async {
      _setViewport(tester, viewport);
      final language = LanguageController(store: _MemoryLanguageStore());
      addTearDown(language.dispose);
      await tester.pumpWidget(_localizedPortal(language));
      await tester.pumpAndSettle();
      expect(find.text('Mock Exam'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();
      expect(find.text('የሙከራ ፈተና'), findsOneWidget);
      expect(find.text('ክልላዊ ፈተና'), findsOneWidget);
      for (final subject in ['ሒሳብ', 'አጠቃላይ ሳይንስ']) {
        await tester.scrollUntilVisible(
          find.text(subject),
          220,
          scrollable: _mockListScrollable(),
        );
        expect(find.text(subject), findsWidgets);
      }

      await tester.tap(find.byKey(const ValueKey('exam-portal-tab-regional')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('regional-exam-list')), findsOneWidget);
      expect(find.text('ይፋዊ የተፈታኝ መታወቂያ'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('exam-portal-year-2018 E.C.')),
      );
      await tester.pumpAndSettle();
      expect(find.text('2015 ዓ.ም.'), findsAtLeastNWidgets(1));
      await tester.tap(find.text('2015 ዓ.ም.').last);
      await tester.pumpAndSettle();
      expect(find.text('2015 ዓ.ም.'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-en')));
      await tester.pumpAndSettle();
      expect(find.text('Regional Exam'), findsOneWidget);
      expect(find.text('2015 E.C.'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();
      for (final subject in ['ሒሳብ', 'አጠቃላይ ሳይንስ']) {
        await tester.scrollUntilVisible(
          find.text(subject),
          220,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('regional-exam-list')),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text(subject), findsWidgets);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Exam gateway displays the paper title in the selected language',
      (tester) async {
    _setViewport(tester, const Size(1280, 800));
    final language = LanguageController(store: _MemoryLanguageStore());
    addTearDown(language.dispose);
    await tester.pumpWidget(_localizedPortal(language));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('language-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-option-am')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ክልላዊ ፈተና'));
    await tester.pumpAndSettle();

    final unlock = find.byKey(const ValueKey('regional-unlock-SCI-08'));
    await tester.ensureVisible(unlock);
    await tester.tap(unlock);
    await tester.pumpAndSettle();

    expect(find.text('አጠቃላይ ሳይንስ የክልል ፈተና'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Portal tabs and responsive layout at $viewport',
        (tester) async {
      _setViewport(tester, viewport);
      await tester.pumpWidget(_portal());
      await tester.pumpAndSettle();

      expect(find.text('Mock Exam'), findsOneWidget);
      expect(find.text('Regional Exam'), findsOneWidget);
      for (final unwanted in [
        'Home',
        'Library & Books',
        'Messages',
        'Announcements',
      ]) {
        expect(find.text(unwanted), findsNothing);
      }

      final yearSelector =
          find.byKey(const ValueKey('exam-portal-year-2018 E.C.'));
      await tester.ensureVisible(yearSelector);
      await tester.tap(yearSelector);
      await tester.pumpAndSettle();
      for (final year in _years) {
        expect(find.text(year), findsWidgets);
      }
      await tester.tap(find.text('2015 E.C.').last);
      await tester.pumpAndSettle();

      for (final subject in _subjects) {
        final title = switch (subject) {
          'English' => 'English Language',
          'Citizenship' => 'Citizenship Education',
          _ => subject,
        };
        final subjectFinder = find.text(title);
        await tester.scrollUntilVisible(
          subjectFinder,
          220,
          scrollable: _mockListScrollable(),
        );
        expect(
          subjectFinder,
          findsWidgets,
        );
      }
      final comprehensive = find.text('All-Subject Comprehensive Model Exam');
      await tester.scrollUntilVisible(
        comprehensive,
        300,
        scrollable: _mockListScrollable(),
      );
      expect(comprehensive, findsOneWidget);
      expect(
        find.byKey(const ValueKey('comprehensive-exam-start')),
        findsOneWidget,
      );

      await tester.tap(find.text('Regional Exam'));
      await tester.pumpAndSettle();
      expect(find.text('Grade 8 Official Regional Ministry Examination'),
          findsOneWidget);
      final regionalYearSelector =
          find.byKey(const ValueKey('exam-portal-year-2015 E.C.'));
      await tester.ensureVisible(regionalYearSelector);
      await tester.tap(regionalYearSelector);
      await tester.pumpAndSettle();
      for (final year in _years) {
        expect(find.text(year), findsWidgets);
      }
      await tester.tap(find.text('2019 E.C.').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Empty exam data does not blank either tab at $viewport',
        (tester) async {
      _setViewport(tester, viewport);
      await tester.pumpWidget(_portal(papersOverride: const []));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('mock-exam-list')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mathematics'),
        220,
        scrollable: _mockListScrollable(),
      );
      expect(find.byKey(const ValueKey('mock-start-MATH-08')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exam-portal-tab-regional')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('regional-exam-list')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mathematics'),
        220,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('regional-exam-list')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(
        find.byKey(const ValueKey('regional-unlock-MATH-08')),
        findsOneWidget,
      );
      expect(find.text('Official Candidate Examination Pass'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Year selection filters available papers at $viewport',
        (tester) async {
      _setViewport(tester, viewport);
      await tester.pumpWidget(
        _portal(
          papersOverride: [
            StudentExamPaper(
              id: 'math-mock-2015',
              title: 'Mathematics Practice Exam',
              subject: 'Mathematics',
              examMode: 'mock_exam',
              examYear: '2015 E.C.',
              durationMinutes: 60,
              questionCount: 4,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final startButton = find.byKey(const ValueKey('mock-start-MATH-08'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('exam-portal-year-2018 E.C.')),
      );
      await tester.tap(
        find.byKey(const ValueKey('exam-portal-year-2018 E.C.')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2015 E.C.').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Mathematics'),
        220,
        scrollable: _mockListScrollable(),
      );
      expect(tester.widget<FilledButton>(startButton).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Regional gateway validates PIN and ethics before unlock',
      (tester) async {
    _setViewport(tester, const Size(1280, 800));
    var started = false;
    await tester.pumpWidget(_portal(
      onStartExam: (_, __) async {
        started = true;
      },
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Regional Exam'));
    await tester.pumpAndSettle();

    final unlock = find.byKey(const ValueKey('regional-unlock-SCI-08'));
    await tester.ensureVisible(unlock);
    await tester.tap(unlock);
    await tester.pumpAndSettle();
    expect(find.text('Ministry Examination Security Gateway'), findsOneWidget);

    final submit = find.byKey(const ValueKey('regional-exam-unlock'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter the invigilator session PIN.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('regional-exam-pin-field')),
      'wrong',
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Confirm the examination ethics certification.'),
        findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Invalid PIN or ethics certification.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('regional-exam-pin-field')),
      'SCI-2018',
    );
    await tester.tap(find.byKey(const ValueKey('regional-exam-unlock')));
    await tester.pumpAndSettle();
    expect(started, isTrue);
    expect(tester.takeException(), isNull);
  });
}

Finder _mockListScrollable() => find.descendant(
      of: find.byKey(const ValueKey('mock-exam-list')),
      matching: find.byType(Scrollable),
    );

Widget _portal({
  StudentExamLaunch? onStartExam,
  List<StudentExamPaper>? papersOverride,
}) {
  return MaterialApp(
    home: _portalScreen(
      onStartExam: onStartExam,
      papersOverride: papersOverride,
    ),
  );
}

Widget _portalScreen({
  StudentExamLaunch? onStartExam,
  List<StudentExamPaper>? papersOverride,
}) {
  final student = AuthUserEntity(
    id: 'mau-g8-student-01',
    username: 'student8',
    fullName: 'Grade Eight Student',
    role: UserRole.student,
    status: AccountStatus.active,
    school: 'MAU Community School',
    mustChangePassword: false,
    gradeSection: 'Grade 8',
  );
  final papers = <StudentExamPaper>[
    for (final year in _years)
      for (final subject in _subjects)
        StudentExamPaper(
          id: '$year-mock-$subject',
          title: '$subject Mock Exam',
          titleAm: '${_subjectAmharic(subject)} የልምምድ ፈተና',
          subject: subject,
          examMode: 'mock_exam',
          examYear: year,
          durationMinutes: 60,
          questionCount: 4,
        ),
    for (final year in _years)
      StudentExamPaper(
        id: '$year-comprehensive',
        title: 'All-Subject Comprehensive Model Exam',
        titleAm: 'የሁሉም ትምህርቶች አጠቃላይ ሞዴል ፈተና',
        subject: 'Mathematics',
        examMode: 'mock_exam',
        examYear: year,
        durationMinutes: 90,
        questionCount: 60,
        isComprehensive: true,
      ),
    for (final year in _years)
      for (final subject in _subjects)
        StudentExamPaper(
          id: '$year-regional-$subject',
          title: '$subject Regional Exam',
          titleAm: '${_subjectAmharic(subject)} የክልል ፈተና',
          subject: subject,
          examMode: 'regional_exam',
          examYear: year,
          durationMinutes: 60,
          questionCount: 4,
        ),
  ];
  return RegionalMockExamPortal(
    student: student,
    schoolStudentId: student.id,
    gradeSection: 'Grade 8',
    papers: papersOverride ?? papers,
    demoMode: true,
    onUnlock: (paper, {pin, required ethicsCertified}) async {
      if (pin != 'SCI-2018' || !ethicsCertified) {
        throw StateError('Invalid PIN or ethics certification.');
      }
      return StudentExamSession(
        sessionToken: 'test-session',
        paper: paper,
        questions: const [
          StudentExamQuestion(
            id: 'question-1',
            prompt: 'What is 2 + 2?',
            options: ['3', '4', '5', '6'],
          ),
        ],
      );
    },
    onStartExam: onStartExam ?? (_, __) async {},
  );
}

Widget _localizedPortal(LanguageController language) =>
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
          home: _portalScreen(),
        ),
      ),
    );

String _subjectAmharic(String subject) => const {
      'Mathematics': 'ሒሳብ',
      'English': 'እንግሊዝኛ',
      'General Science': 'አጠቃላይ ሳይንስ',
      'ሕብረተሰብ': 'ሕብረተሰብ',
      'Citizenship': 'ዜግነት',
      'አማርኛ': 'አማርኛ',
    }[subject]!;

void _setViewport(WidgetTester tester, Size viewport) {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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
