import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/app/app_router.dart';
import 'package:saamep_frontend/core/theme/app_theme.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';
import 'package:saamep_frontend/features/admin/data/repositories/demo_admin_repository.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/presentation/navigation/user_role_presentation.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';
import 'package:saamep_frontend/features/learning/presentation/student_subject_tile.dart';

const _subjects = [
  'Mathematics',
  'English',
  'General Science',
  'ሕብረተሰብ',
  'Citizenship',
  'አማርኛ',
];
const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  for (final grade in [8]) {
    test('Demo curriculum has books, quizzes, and exams for Grade $grade only',
        () {
      final repository = InMemoryDemoRepository();
      final allBookIds = <String>{};

      for (final subject in _subjects) {
        final books = repository.materials
            .where((material) =>
                material.subject == subject &&
                material.grade == 'Grade $grade' &&
                material.isPublished &&
                material.materialType != null)
            .toList();
        final quizzes = repository.quizzes
            .where((quiz) =>
                quiz.subject == subject &&
                quiz.grade == 'Grade $grade' &&
                quiz.isPublished)
            .toList();
        final exams = repository.pastExams
            .where((exam) =>
                exam.subject == subject &&
                exam.grade == 'Grade $grade' &&
                exam.isPublished)
            .toList();
        final videos = repository.materials
            .where((material) =>
                material.subject == subject &&
                material.grade == 'Grade $grade' &&
                material.isPublished &&
                material.kind == 'Video URL')
            .toList();

        expect(books, hasLength(3), reason: 'Grade $grade $subject books');
        expect(quizzes, hasLength(2), reason: 'Grade $grade $subject quizzes');
        expect(exams, hasLength(5), reason: 'Grade $grade $subject exams');
        expect(videos, hasLength(2), reason: 'Grade $grade $subject videos');
        for (final book in books) {
          expect(allBookIds.add(book.id), isTrue, reason: 'Unique ${book.id}');
          expect(book.contentJson?['chapters'], isA<List>());
          expect((book.contentJson?['chapters'] as List), hasLength(3));
        }
        for (final assessment in [...quizzes, ...exams]) {
          expect(
            repository.questions
                .where((question) => question.quizId == assessment.id),
            hasLength(4),
            reason: '${assessment.title} question count',
          );
          expect(assessment.durationMinutes, greaterThan(0));
        }
        for (final video in videos) {
          expect(video.content, matches(RegExp(r'youtube\.com/watch\?v=')));
          expect(video.durationSeconds, greaterThan(0));
          expect(video.thumbnailUrl, startsWith('https://i.ytimg.com/vi/'));
        }
      }
      expect(
        repository.materials.every((material) => material.grade == 'Grade 8'),
        isTrue,
      );
      expect(
          repository.quizzes.every((quiz) => quiz.grade == 'Grade 8'), isTrue);
      expect(
        repository.pastExams.every((exam) => exam.grade == 'Grade 8'),
        isTrue,
      );
    });
  }

  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    for (final grade in [8]) {
      testWidgets(
        'All Grade $grade subject workspaces work at $viewport',
        (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final directory = Directory(
            '${Directory.systemTemp.path}\\saamep-all-subjects-'
            '$grade-${viewport.width.toInt()}-'
            '${DateTime.now().microsecondsSinceEpoch}',
          )..createSync();
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
            _pathProviderChannel,
            (call) async => directory.path,
          );
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(_pathProviderChannel, null);
          });
          await tester.runAsync(
            () => initializeDemoPersistence(directoryPath: directory.path),
          );
          addTearDown(() => directory.delete(recursive: true));

          final repository = InMemoryDemoRepository();
          final studentAccount = repository.accounts.singleWhere(
            (account) => account.user.username == 'seble',
          );
          await DemoAdminRepository(repository).setUserStatus(
            studentAccount.user.id,
            AccountStatus.active,
            gradeSection: 'Grade $grade / Section A',
          );
          final authRepository = DemoAuthRepository(
            demoRepository: repository,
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

          final demoProvider = DemoProvider(repository: repository);
          final appearance = AppearanceProvider(
            read: (_) async => null,
            write: (_, __) async {},
          );
          addTearDown(auth.dispose);
          addTearDown(demoProvider.dispose);
          addTearDown(appearance.dispose);

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: auth),
                ChangeNotifierProvider<DemoProvider?>.value(
                  value: demoProvider,
                ),
                ChangeNotifierProvider<AppearanceProvider>.value(
                  value: appearance,
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                initialRoute: UserRole.student.routeName,
                onGenerateRoute: AppRouter.onGenerateRoute,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final pointer = TestPointer(40, PointerDeviceKind.mouse);

          for (final subject in _subjects) {
            final textbook = repository.materials.firstWhere(
              (material) =>
                  material.subject == subject &&
                  material.grade == 'Grade $grade' &&
                  material.materialType == 'textbook',
            );
            if (subject == 'Mathematics') {
              final subjectTile = find
                  .ancestor(
                    of: find.text(subject).first,
                    matching: find.byType(StudentSubjectTile),
                  )
                  .first;
              expect(
                find.descendant(
                  of: subjectTile,
                  matching: find.text('2 Quizzes'),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: subjectTile,
                  matching: find.textContaining('Books •'),
                ),
                findsOneWidget,
              );
              await tester.sendEventToBinding(
                pointer.hover(tester.getCenter(subjectTile)),
              );
              await tester.pump();
              await tester.tap(subjectTile);
            } else {
              await tester.tap(find.byTooltip('Open student navigation'));
              await tester.pumpAndSettle();
              await tester.tap(find.widgetWithText(ListTile, subject).last);
            }
            await tester.pumpAndSettle();

            expect(find.text(subject), findsWidgets);
            expect(
              find.text('Grade $grade • MAU Community School'),
              findsOneWidget,
            );
            final tabs = find.byType(SegmentedButton<int>);
            expect(tabs, findsOneWidget);
            expect(find.textContaining('Books ('), findsOneWidget);
            expect(find.textContaining('Quizzes ('), findsOneWidget);
            expect(find.textContaining('Exams ('), findsNWidgets(2));
            expect(find.textContaining('Videos (2)'), findsOneWidget);

            if (subject == 'Mathematics') {
              final search = find.byKey(
                const ValueKey('demo-student-books-search'),
              );
              await tester.ensureVisible(search);
              await tester.enterText(search, 'no matching book');
              await tester.pumpAndSettle();
              await tester.tap(find.text('Textbooks').hitTestable());
              await tester.pumpAndSettle();
              await tester.tap(find.text('Subjects').last);
              await tester.pumpAndSettle();
              await tester.tap(find.byTooltip('Open student navigation'));
              await tester.pumpAndSettle();
              await tester.tap(
                find.widgetWithText(ListTile, 'English').last,
              );
              await tester.pumpAndSettle();
              expect(find.text('English'), findsWidgets);
              final resetSearch = find.byKey(
                const ValueKey('demo-student-books-search'),
              );
              final searchInput = find.descendant(
                of: resetSearch,
                matching: find.byType(EditableText),
              );
              expect(
                tester.widget<EditableText>(searchInput).controller.text,
                isEmpty,
              );
              final allFilterFinder = find.widgetWithText(FilterChip, 'All');
              await tester.ensureVisible(allFilterFinder);
              final allFilter = tester.widget<FilterChip>(allFilterFinder);
              expect(allFilter.selected, isTrue);
              await tester.tap(find.text('Subjects').last);
              await tester.pumpAndSettle();
              await tester.tap(find.byTooltip('Open student navigation'));
              await tester.pumpAndSettle();
              await tester.tap(
                find.widgetWithText(ListTile, subject).last,
              );
              await tester.pumpAndSettle();
            }

            final card = find.byKey(
              ValueKey('demo-student-book-${textbook.id}'),
            );
            await tester.scrollUntilVisible(
              card,
              300,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text(textbook.title), findsOneWidget);
            expect(card, findsOneWidget, reason: 'Grade $grade $subject');
            await tester.pumpAndSettle();
            final download = find.descendant(
              of: card,
              matching: find.widgetWithText(
                OutlinedButton,
                'Download PDF',
              ),
            );
            expect(download, findsOneWidget);
            await tester.sendEventToBinding(
              pointer.hover(tester.getCenter(download)),
            );
            await tester.tap(download);
            await tester.pumpAndSettle();
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();

            final open = find.descendant(
              of: card,
              matching: find.widgetWithText(FilledButton, 'Open / Read'),
            );
            await tester.tap(open);
            await tester.pumpAndSettle();
            expect(find.text(textbook.title), findsOneWidget);
            expect(
              find.text('Chapter 1: Foundations'),
              findsAtLeastNWidgets(1),
              reason: 'Grade $grade $subject reader chapter',
            );
            final nextChapter =
                find.widgetWithText(FilledButton, 'Next Chapter');
            await tester.ensureVisible(nextChapter);
            await tester.tap(nextChapter);
            await tester.pumpAndSettle();
            expect(find.text('Chapter 2: Worked example'),
                findsAtLeastNWidgets(1));
            await tester.tap(find.byTooltip('Close reader'));
            await tester.pumpAndSettle();

            final quizzesTab = find.descendant(
              of: tabs,
              matching: find.textContaining('Quizzes ('),
            );
            await tester.scrollUntilVisible(
              quizzesTab,
              -300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.tap(quizzesTab);
            await tester.pumpAndSettle();
            final start = find.widgetWithText(FilledButton, 'Start').first;
            await tester.scrollUntilVisible(
              start,
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.tap(start);
            await tester.pump();
            expect(find.text('Question 1 of 4'), findsOneWidget);
            await tester.tap(find.text('Submit').last);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Submit Exam').last);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Continue studying'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final videoTab = find.textContaining('Videos (2)');
            await tester.scrollUntilVisible(
              videoTab,
              -300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.tap(videoTab);
            await tester.pumpAndSettle();
            final video = repository.materials.firstWhere(
              (material) =>
                  material.subject == subject &&
                  material.grade == 'Grade $grade' &&
                  material.kind == 'Video URL',
            );
            await tester.scrollUntilVisible(
              find.text(video.title),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.byTooltip('Watch video'), findsAtLeastNWidgets(1));
            if (subject == _subjects.last) {
              final offlineSwitch = find.byType(SwitchListTile);
              await tester.scrollUntilVisible(
                offlineSwitch,
                -300,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.tap(offlineSwitch);
              await tester.pumpAndSettle();
              await tester.scrollUntilVisible(
                find.text(video.title),
                300,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.tap(find.byTooltip('Watch video').first);
              await tester.pumpAndSettle();
              expect(
                find.text('Internet Connection Required for Video Streaming.'),
                findsOneWidget,
              );
              await tester.pump(const Duration(seconds: 5));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('Subjects').last);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  }
}
