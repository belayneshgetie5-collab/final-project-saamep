import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/app/app_router.dart';
import 'package:saamep_frontend/core/theme/app_theme.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';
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
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Student Books reader, progress, and offline flow at $viewport',
        (tester) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final directory = Directory(
        '${Directory.systemTemp.path}\\saamep-books-flow-'
        '${DateTime.now().microsecondsSinceEpoch}',
      )..createSync();
      await tester.runAsync(
        () => initializeDemoPersistence(directoryPath: directory.path),
      );
      addTearDown(() => directory.delete(recursive: true));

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
      final user = await auth.login();
      expect(user, isNotNull);

      final demoProvider = DemoProvider(repository: repository);
      final student = user!;
      final account = repository.accounts.singleWhere(
        (item) => item.user.username == student.username,
      );
      final grade = account.gradeSection ?? '';
      expect(grade, 'Grade 8');
      demoProvider.addMaterial(DemoMaterial(
        id: 'teacher-book-shared-${viewport.width.toInt()}',
        subject: 'Mathematics',
        grade: grade,
        chapter: 'Chapter 1: Number Systems',
        title: 'Teacher uploaded number notes',
        kind: 'Textbook',
        content: 'A teacher-uploaded note shared with Student Books.',
        materialType: 'textbook',
        fileFormat: 'text',
      ));
      demoProvider.addMaterial(DemoMaterial(
        id: 'teacher-video-shared-${viewport.width.toInt()}',
        subject: 'Mathematics',
        grade: grade,
        chapter: 'Chapter 1: Number Systems',
        title: 'Teacher-uploaded video lesson',
        kind: 'YouTube Lesson',
        content: 'https://www.youtube.com/watch?v=abcdefghijk',
        durationSeconds: 300,
      ));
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
            ChangeNotifierProvider<DemoProvider?>.value(value: demoProvider),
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
      expect(tester.takeException(), isNull);

      const subjects = [
        'Mathematics',
        'English',
        'General Science',
        'ሕብረተሰብ',
        'Citizenship',
        'አማርኛ',
      ];
      for (final subject in subjects) {
        expect(
          repository.materials.any((material) =>
              material.subject == subject &&
              material.grade == 'Grade 8' &&
              material.materialType == 'textbook'),
          isTrue,
        );
        expect(
          repository.materials.any((material) =>
              material.subject == subject &&
              material.grade == 'Grade 8' &&
              material.materialType == 'pdf_note'),
          isTrue,
        );
      }

      final book = repository.materials.firstWhere(
        (item) =>
            item.subject == 'Mathematics' &&
            item.grade == grade &&
            item.materialType == 'textbook',
      );
      final uncachedBook = repository.materials.firstWhere(
        (item) =>
            item.subject == 'Mathematics' &&
            item.grade == grade &&
            item.materialType == 'recommendation',
      );

      await tester.tap(find.text('Mathematics').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Digital library'), findsOneWidget);
      expect(find.textContaining('Quizzes ('), findsOneWidget);
      expect(find.textContaining('Exams ('), findsNWidgets(2));
      expect(find.textContaining('Videos ('), findsOneWidget);
      expect(
          find.textContaining('$grade • MAU Community School'), findsOneWidget);
      final uploadedBookTitle = find.text('Teacher uploaded number notes');
      if (uploadedBookTitle.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          uploadedBookTitle,
          240,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(uploadedBookTitle, findsOneWidget);
      expect(tester.takeException(), isNull);

      final pointer = TestPointer(12, PointerDeviceKind.mouse);
      final bookCard = find.byKey(ValueKey('demo-student-book-${book.id}'));
      await tester.ensureVisible(bookCard);
      await tester.pumpAndSettle();
      await tester
          .sendEventToBinding(pointer.hover(tester.getCenter(bookCard)));
      await tester.pump();
      expect(tester.takeException(), isNull);

      final openButton = find.descendant(
        of: bookCard,
        matching: find.widgetWithText(FilledButton, 'Open / Read'),
      );
      await tester.ensureVisible(openButton);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(openButton)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(openButton);
      await tester.pumpAndSettle();
      expect(find.text(book.title), findsOneWidget);
      expect(find.text('Chapter 1: Foundations'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      final nextChapter = find.widgetWithText(FilledButton, 'Next Chapter');
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(nextChapter)),
      );
      await tester.pump();
      await tester.tap(nextChapter);
      await tester.pumpAndSettle();
      expect(find.text('Chapter 2: Worked example'), findsAtLeastNWidgets(1));
      expect(
        repository
            .materialProgressFor(student.username, book.id)
            ?.progressPercent,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Save Offline'));
      await tester.pumpAndSettle();
      expect(find.text('Saved Offline'), findsAtLeastNWidgets(1));
      expect(
          repository.isMaterialOfflineFor(student.username, book.id), isTrue);
      final restored = InMemoryDemoRepository.restore();
      expect(
        restored.isMaterialOfflineFor(student.username, book.id),
        isTrue,
      );
      expect(
        restored
            .materialProgressFor(student.username, book.id)
            ?.lastChapterIndex,
        1,
      );
      await tester.tap(find.byTooltip('Close reader'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Subjects').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline Mode'));
      await tester.pumpAndSettle();
      final savedCard = find.byKey(ValueKey('demo-student-book-${book.id}'));
      final savedOpenButton = find.descendant(
        of: savedCard,
        matching: find.widgetWithText(FilledButton, 'Continue'),
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.ensureVisible(savedOpenButton);
      await tester.pumpAndSettle();
      await tester.tap(savedOpenButton);
      await tester.pumpAndSettle();
      expect(find.text('Chapter 2: Worked example'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close reader'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Subjects').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();
      final uncachedCard =
          find.byKey(ValueKey('demo-student-book-${uncachedBook.id}'));
      final uncachedOpenButton = find.descendant(
        of: uncachedCard,
        matching: find.widgetWithText(FilledButton, 'Open / Read'),
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.ensureVisible(uncachedOpenButton);
      await tester.pumpAndSettle();
      await tester.tap(uncachedOpenButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Offline - Connect to Internet to Read this uncached book.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close reader'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Subjects').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mathematics').hitTestable().first);
      await tester.pumpAndSettle();
      final videosTab = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.textContaining('Videos ('),
      );
      await tester.ensureVisible(videosTab);
      await tester.pumpAndSettle();
      await tester.tap(videosTab);
      await tester.pumpAndSettle();
      final watchVideo = find.byTooltip('Watch video').first;
      await tester.ensureVisible(watchVideo);
      await tester.pumpAndSettle();
      await tester.tap(watchVideo);
      await tester.pumpAndSettle();
      expect(
        find.text('Internet Connection Required for Video Streaming.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
