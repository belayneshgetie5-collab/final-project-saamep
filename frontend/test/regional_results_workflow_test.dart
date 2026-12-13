import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/features/learning/domain/learning_repository.dart';
import 'package:saamep_frontend/features/learning/domain/regional_results.dart';
import 'package:saamep_frontend/features/learning/presentation/providers/learning_provider.dart';
import 'package:saamep_frontend/features/learning/presentation/student_regional_results_screen.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    for (final languageCode in const ['en', 'am']) {
      testWidgets(
        'below-threshold official average shows a localized support badge at $viewport ($languageCode)',
        (tester) async {
          _setViewport(tester, viewport);
          final provider = LearningProvider(
            repository: _ResultsRepository(supportNeeded: true),
          );
          addTearDown(provider.dispose);
          await tester.pumpWidget(
            _localized(
              languageCode,
              Scaffold(
                body: StudentRegionalResultsScreen(
                  provider: provider,
                  studentGrade: 8,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              languageCode == 'am' ? 'ድጋፍ ያስፈልገዋል' : 'Needs Support',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'sealed receipt contains no score details at $viewport ($languageCode)',
        (tester) async {
          _setViewport(tester, viewport);
          var returned = false;
          await tester.pumpWidget(_localized(
            languageCode,
            Scaffold(
              body: SealedRegionalExamReceipt(
                onReturn: () => returned = true,
              ),
            ),
          ));
          await tester.pumpAndSettle();

          final expectedTitle = languageCode == 'am'
              ? 'የክልል ፈተና ተላክቷል እና ተዘግቷል'
              : 'Regional Exam Submitted & Sealed';
          expect(find.text(expectedTitle), findsOneWidget);
          expect(
            find.text(
              languageCode == 'am'
                  ? 'መልሶችዎ በደህና ተመዝግበዋል። አስተዳዳሪው ይፋዊ ውጤቶችን ካተመ በኋላ የውጤት ክፍሉን ይመልከቱ።'
                  : 'Your answers are securely recorded. Check your Results section once the Administrator publishes official results.',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('score'), findsNothing);
          expect(find.textContaining('correct answer'), findsNothing);
          expect(find.textContaining('Explain This'), findsNothing);
          expect(find.textContaining('At-Risk'), findsNothing);
          await tester.tap(
            find.byKey(const ValueKey('regional-exam-return-action')),
          );
          expect(returned, isTrue);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'published student Results contains only owner records at $viewport ($languageCode)',
        (tester) async {
          _setViewport(tester, viewport);
          final repository = _ResultsRepository();
          final provider = LearningProvider(repository: repository);
          addTearDown(provider.dispose);
          await tester.pumpWidget(
            _localized(
              languageCode,
              Scaffold(
                body: StudentRegionalResultsScreen(
                  provider: provider,
                  studentGrade: 8,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              languageCode == 'am' ? 'ውጤቶች' : 'Results',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining('Aster Student', findRichText: true),
            findsOneWidget,
          );
          expect(find.textContaining('@aster8', findRichText: true),
              findsOneWidget);
          expect(
            find.textContaining('MAU Community School', findRichText: true),
            findsOneWidget,
          );
          expect(find.text('80.0%'), findsOneWidget);
          expect(
            find.text(
              languageCode == 'am' ? 'ተሻግሯል / አልፏል' : 'Promoted / Passed',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('Intruder'), findsNothing);
          expect(find.textContaining('Grade 7'), findsNothing);
          expect(find.textContaining('73/100'), findsNothing);
          final resultsList = find.descendant(
            of: find.byKey(const ValueKey('student-regional-results-view')),
            matching: find.byType(Scrollable),
          );
          for (final subject in languageCode == 'am'
              ? ['ሒሳብ', 'እንግሊዝኛ', 'አጠቃላይ ሳይንስ', 'ሕብረተሰብ', 'ዜግነት', 'አማርኛ']
              : [
                  'Mathematics',
                  'English',
                  'General Science',
                  'ሕብረተሰብ',
                  'Citizenship',
                  'አማርኛ',
                ]) {
            await tester.scrollUntilVisible(
              find.text(subject),
              240,
              scrollable: resultsList.first,
            );
            expect(find.text(subject), findsWidgets);
          }
          await tester.scrollUntilVisible(
            find.text(
              languageCode == 'am'
                  ? 'ይፋዊ ውጤት በመጠባበቅ ላይ'
                  : 'Pending official results',
            ),
            240,
            scrollable: resultsList.first,
          );
          expect(
            find.textContaining(languageCode == 'am' ? 'በመጠባበቅ' : 'Pending'),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

Widget _localized(String languageCode, Widget home) =>
    ChangeNotifierProvider<LanguageController>(
      create: (_) => LanguageController(store: _MemoryLanguageStore())
        ..setLanguage(languageCode),
      child: Consumer<LanguageController>(
        builder: (context, language, _) => MaterialApp(
          locale: Locale(language.languageCode),
          supportedLocales: const [Locale('en'), Locale('am')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );

void _setViewport(WidgetTester tester, Size viewport) {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _MemoryLanguageStore implements LanguagePreferenceStore {
  @override
  Future<String?> readLanguage() async => 'en';

  @override
  Future<void> writeLanguage(String languageCode) async {}
}

class _ResultsRepository
    implements LearningRepository, StudentRegionalResultsRepository {
  _ResultsRepository({this.supportNeeded = false});

  final bool supportNeeded;

  @override
  Future<StudentRegionalResults> loadStudentRegionalResults() async =>
      StudentRegionalResults(
        fullName: 'Aster Student',
        username: 'aster8',
        rollNo: 'G8-031',
        school: 'MAU Community School',
        grade: 8,
        section: 'A',
        published: [
          PublishedRegionalResult(
            subject: 'Mathematics',
            examYear: '2019 E.C.',
            score: supportNeeded ? 40 : 82,
            totalQuestions: 100,
            percentage: supportNeeded ? 40 : 82,
            status: supportNeeded ? 'Needs Support' : 'Promoted',
          ),
          PublishedRegionalResult(
            subject: 'Citizenship',
            examYear: '2019 E.C.',
            score: supportNeeded ? 50 : 78,
            totalQuestions: 100,
            percentage: supportNeeded ? 50 : 78,
            status: 'Promoted',
          ),
        ],
        pending: [
          PendingRegionalResult(
            subject: 'English',
            examYear: '2019 E.C.',
            submittedAt: null,
          ),
        ],
      );

  @override
  Future<void> submitRegionalExam(
    String examId,
    String sessionToken,
    List<Map<String, Object?>> answers,
  ) async {}

  @override
  Future<StudentRegionalResults> loadParentRegionalResults(
    String studentId,
  ) async =>
      loadStudentRegionalResults();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
