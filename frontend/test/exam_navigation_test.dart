import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/learning/domain/learning_entities.dart';
import 'package:saamep_frontend/features/learning/presentation/exam_taking_screen.dart';
import 'package:saamep_frontend/features/learning/presentation/regional_mock_exam_portal.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    for (final language in const ['en', 'am']) {
      for (final mode in const ['mock_exam', 'regional_exam']) {
        testWidgets(
          '$mode navigation works in $language at $viewport',
          (tester) async {
            _setViewport(tester, viewport);
            final paper = StudentExamPaper(
              id: '$mode-math',
              title: 'Mathematics Exam',
              titleAm: 'የሒሳብ ፈተና',
              subject: 'Mathematics',
              examMode: mode,
              examYear: '2018 E.C.',
              durationMinutes: 60,
              questionCount: 12,
            );
            final navigatorKey = GlobalKey<NavigatorState>();

            await tester.pumpWidget(
              MaterialApp(
                navigatorKey: navigatorKey,
                locale: Locale(language),
                supportedLocales: const [Locale('en'), Locale('am')],
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: RegionalMockExamPortal(
                  student: const AuthUserEntity(
                    id: 'student-1',
                    username: 'student',
                    fullName: 'Test Student',
                    role: UserRole.student,
                    status: AccountStatus.active,
                    school: 'MAU Community School',
                    mustChangePassword: false,
                    gradeSection: 'Grade 8',
                  ),
                  schoolStudentId: 'student-1',
                  gradeSection: 'Grade 8',
                  papers: [paper],
                  initialTab: mode == 'regional_exam' ? 1 : 0,
                  demoMode: true,
                  onUnlock: (requestedPaper,
                      {pin, required ethicsCertified}) async {
                    if (mode == 'regional_exam') {
                      expect(pin, 'MATH-2018');
                      expect(ethicsCertified, isTrue);
                    }
                    return StudentExamSession(
                      sessionToken: 'test-session',
                      paper: requestedPaper,
                      questions: [
                        for (var index = 1; index <= 12; index++)
                          StudentExamQuestion(
                            id: 'question-$index',
                            prompt: 'Question $index prompt',
                            options: const ['A', 'B', 'C', 'D'],
                          ),
                      ],
                    );
                  },
                  onStartExam: (startedPaper, session) async {
                    await navigatorKey.currentState!.push<void>(
                      MaterialPageRoute(
                        builder: (_) => ExamTakingScreen<void>(
                          title: startedPaper.title,
                          durationMinutes: startedPaper.durationMinutes,
                          fullScreen: true,
                          questions: [
                            for (final question in session.questions)
                              ExamQuestionDisplay(
                                prompt: question.prompt,
                                options: question.options,
                              ),
                          ],
                          onSubmit: (_) async {},
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();

            if (mode == 'mock_exam') {
              final start = find.byKey(const ValueKey('mock-start-MATH-08'));
              await tester.drag(
                find.byKey(const ValueKey('mock-exam-list')),
                const Offset(0, -650),
              );
              await tester.pumpAndSettle();
              await tester.scrollUntilVisible(
                start,
                220,
                scrollable: _listScrollable('mock-exam-list'),
              );
              await tester.tap(start);
            } else {
              final unlock =
                  find.byKey(const ValueKey('regional-unlock-MATH-08'));
              await tester.drag(
                find.byKey(const ValueKey('regional-exam-list')),
                const Offset(0, -650),
              );
              await tester.pumpAndSettle();
              await tester.scrollUntilVisible(
                unlock,
                220,
                scrollable: _listScrollable('regional-exam-list'),
              );
              await tester.tap(unlock);
              await tester.pumpAndSettle();
              await tester.enterText(
                find.byKey(const ValueKey('regional-exam-pin-field')),
                'MATH-2018',
              );
              await tester.ensureVisible(find.byType(Checkbox));
              await tester.tap(find.byType(Checkbox));
              final submit = find.byKey(const ValueKey('regional-exam-unlock'));
              await tester.ensureVisible(submit);
              await tester.tap(submit);
            }
            await tester.pumpAndSettle();

            final navigationButton =
                find.byKey(const ValueKey('exam-navigation-button'));
            expect(navigationButton, findsOneWidget);
            expect(tester.getSize(navigationButton), const Size(52, 52));
            await tester.tap(navigationButton);
            await tester.pumpAndSettle();

            expect(
              find.text(language == 'am' ? 'የፈተና ሰሌዳ' : 'Exam Navigation'),
              findsOneWidget,
            );
            final grid = tester.widget<GridView>(
              find.byKey(const ValueKey('exam-navigation-question-grid')),
            );
            final delegate =
                grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
            expect(delegate.crossAxisCount, 6);
            expect(delegate.childAspectRatio, 1.85);
            expect(
              find.text(language == 'am' ? 'የተመለሰ' : 'Answered'),
              findsOneWidget,
            );
            expect(
              find.text(language == 'am' ? 'ያልተመለሰ' : 'Unanswered'),
              findsOneWidget,
            );
            expect(
                find.text(language == 'am' ? 'ዝጋ' : 'Close'), findsOneWidget);

            await tester
                .tap(find.byKey(const ValueKey('exam-navigation-close')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('exam-option-0-0')));
            await tester.tap(
              find.byKey(const ValueKey('exam-next-or-submit-button')),
            );
            await tester.pumpAndSettle();
            await tester.tap(navigationButton);
            await tester.pumpAndSettle();

            expect(
              find.text(
                language == 'am' ? 'ከ 12 ውስጥ 1 ተመልሷል' : '1 of 12 answered',
              ),
              findsOneWidget,
            );
            await tester.tap(
              find.byKey(const ValueKey('exam-navigation-question-9')),
            );
            await tester.pumpAndSettle();
            expect(find.text('Question 9 prompt'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}

Finder _listScrollable(String key) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(Scrollable),
    );

void _setViewport(WidgetTester tester, Size viewport) {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
