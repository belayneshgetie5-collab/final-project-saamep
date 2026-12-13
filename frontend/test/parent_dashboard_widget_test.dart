import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/localization/language_selector.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/presentation/demo_dashboard.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('Parent dashboard is responsive and switches language at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final snapshotDirectory = Directory(
        '${Directory.systemTemp.path}\\saamep-parent-test-'
        '${DateTime.now().microsecondsSinceEpoch}',
      )..createSync();
      await tester.runAsync(
        () => initializeDemoPersistence(directoryPath: snapshotDirectory.path),
      );
      addTearDown(() => snapshotDirectory.delete(recursive: true));

      final repository = InMemoryDemoRepository();
      final quiz = repository.quizzes.first;
      final questions = repository.questions
          .where((question) => question.quizId == quiz.id)
          .toList();
      expect(questions, isNotEmpty);
      repository.submitQuiz(
        username: 'seble',
        subject: quiz.subject,
        quizId: quiz.id,
        assessmentType: 'Quiz',
        answers: questions.map((question) => question.correctIndex).toList(),
      );
      final demo = DemoProvider(repository: repository);
      final authRepository = DemoAuthRepository(demoRepository: repository);
      final auth = AuthProvider(
        loginUseCase: LoginUseCase(authRepository),
        registerUserUseCase: RegisterUserUseCase(authRepository),
        recoverPasswordUseCase: RecoverPasswordUseCase(authRepository),
        logoutUseCase: LogoutUseCase(authRepository),
        getCurrentUserUseCase: GetCurrentUserUseCase(authRepository),
        authRepository: authRepository,
        isDemoMode: true,
      );
      auth.setSelectedRole(UserRole.parent);
      auth.setUsername('parent_mengstu');
      auth.setPassword('password123');
      expect(await auth.login(), isNotNull);

      final appearance = AppearanceProvider(
        read: (_) async => null,
        write: (_, __) async {},
      );
      final language = LanguageController(store: _MemoryLanguageStore());
      addTearDown(demo.dispose);
      addTearDown(auth.dispose);
      addTearDown(appearance.dispose);
      addTearDown(language.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<DemoProvider?>.value(value: demo),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<AppearanceProvider>.value(value: appearance),
            ChangeNotifierProvider<LanguageController>.value(value: language),
          ],
          child: Consumer<LanguageController>(
            builder: (context, controller, _) => MaterialApp(
              locale: Locale(controller.languageCode),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('en'), Locale('am')],
              home: const Column(
                children: [
                  GlobalLanguageBar(),
                  Expanded(child: DemoActorDashboard(role: UserRole.parent)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Parent ID'), findsOneWidget);
      expect(find.text('MAU-PARENT-001'), findsOneWidget);
      expect(find.text('Seble Mekonnen'), findsOneWidget);
      expect(find.text('100%'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('አማርኛ').last);
      await tester.pumpAndSettle();
      expect(find.text('ልጆች'), findsWidgets);

      await tester.tap(find.text('እድገት').last);
      await tester.pumpAndSettle();
      expect(find.text('የማየት ብቻ ሁነታ'), findsOneWidget);
      expect(
        find.text('ወላጆች እድገትን ብቻ ማየት ይችላሉ፤ ፈተናዎችና ማስተካከያዎች ተሰናክለዋል።'),
        findsOneWidget,
      );
      expect(find.byType(Checkbox), findsNothing);
      await tester.scrollUntilVisible(
        find.text('የምዕራፍ ብቃት ካርታ'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('የምዕራፍ ብቃት ካርታ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('የቤት ድጋፍ ማጠቃለያ'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('የቤት ድጋፍ ማጠቃለያ'), findsOneWidget);
      expect(find.text('አልተጀመረም'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('ጨለማ ሁነታን አብራ'));
      await tester.pumpAndSettle();
      expect(appearance.darkMode, isTrue);
      await tester.tap(find.byTooltip('ከፍተኛ ንፅፅርን አብራ'));
      await tester.pumpAndSettle();
      expect(appearance.highContrast, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}

class _MemoryLanguageStore implements LanguagePreferenceStore {
  String? value;

  @override
  Future<String?> readLanguage() async => value;

  @override
  Future<void> writeLanguage(String languageCode) async {
    value = languageCode;
  }
}
