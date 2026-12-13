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
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets(
      'Demo Student dashboard renders all subjects and tabs at $viewport',
      (tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final snapshotDirectory = Directory(
          '${Directory.systemTemp.path}\\saamep-student-widget-'
          '${DateTime.now().microsecondsSinceEpoch}',
        )..createSync();
        await tester.runAsync(
          () => initializeDemoPersistence(
            directoryPath: snapshotDirectory.path,
          ),
        );
        addTearDown(() => snapshotDirectory.delete(recursive: true));

        final repository = InMemoryDemoRepository();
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

        expect(tester.takeException(), isNull);
        for (final subject in const [
          'Mathematics',
          'English',
          'General Science',
          'ሕብረተሰብ',
          'Citizenship',
          'አማርኛ',
        ]) {
          expect(find.text(subject).hitTestable(), findsOneWidget);
        }

        final pointer = TestPointer(1, PointerDeviceKind.mouse);
        final firstSubjectCenter =
            tester.getCenter(find.text('Mathematics').hitTestable());
        await tester.sendEventToBinding(pointer.hover(firstSubjectCenter));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Mathematics').hitTestable());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final quizTab = find.textContaining('Quizzes (');
        await tester.tap(quizTab);
        await tester.pumpAndSettle();
        expect(find.text('Available quizzes'), findsOneWidget);

        final startButtons = find.widgetWithText(FilledButton, 'Start');
        await tester.scrollUntilVisible(
          startButtons.first,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final startButton = startButtons.first;
        await tester.sendEventToBinding(
          pointer.hover(tester.getCenter(startButton)),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.tap(startButton);
        await tester.pump();
        await tester.tap(find.text('Submit').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit Exam').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final explainButton = find.text('Explain This');
        if (explainButton.evaluate().isNotEmpty) {
          final reviewTile = find.ancestor(
            of: explainButton.first,
            matching: find.byType(ListTile),
          );
          await tester.sendEventToBinding(
            pointer.hover(tester.getCenter(reviewTile.first)),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.sendEventToBinding(
            pointer.hover(tester.getCenter(explainButton.first)),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.tap(explainButton.first);
          await tester.pumpAndSettle();
          expect(find.text('Step-by-step explanation'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await tester.tap(find.text('Continue studying'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Analytics').last);
        await tester.pumpAndSettle();
        expect(
          find.text('Academic Performance & Analytics').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Study Plan').last);
        await tester.pumpAndSettle();
        expect(find.text('Study Plan').hitTestable(), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Profile').last);
        await tester.pumpAndSettle();
        expect(find.text('Student Profile').hitTestable(), findsOneWidget);
        await tester.drag(find.byType(ListView).last, const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Logout').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Logout'));
        await tester.pumpAndSettle();
        expect(find.text('Login').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
      'Demo offline uncached explanation shows a clean connection prompt',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final snapshotDirectory = Directory(
      '${Directory.systemTemp.path}\\saamep-student-offline-explain-'
      '${DateTime.now().microsecondsSinceEpoch}',
    )..createSync();
    await tester.runAsync(
      () => initializeDemoPersistence(directoryPath: snapshotDirectory.path),
    );
    addTearDown(() => snapshotDirectory.delete(recursive: true));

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
          ChangeNotifierProvider<AppearanceProvider>.value(value: appearance),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          initialRoute: UserRole.student.routeName,
          onGenerateRoute: AppRouter.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mathematics').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Quizzes ('));
    await tester.pumpAndSettle();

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

    final startButton = find.widgetWithText(FilledButton, 'Start').first;
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Exam').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explain This').first);
    await tester.pumpAndSettle();

    expect(find.text('Check Internet Connection'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
