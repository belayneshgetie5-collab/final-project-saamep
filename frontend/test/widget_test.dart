import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/app/app_router.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';
import 'package:saamep_frontend/core/theme/app_theme.dart';
import 'package:saamep_frontend/features/admin/data/repositories/demo_admin_repository.dart';
import 'package:saamep_frontend/features/admin/presentation/providers/admin_provider.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/get_current_user_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/login_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/recover_password_usecase.dart';
import 'package:saamep_frontend/features/auth/domain/usecases/register_user_usecase.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';
import 'package:saamep_frontend/features/auth/presentation/screens/login_screen.dart';
import 'package:saamep_frontend/features/auth/presentation/screens/signup_screen.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  test('light application theme uses light surfaces and readable contrast', () {
    final theme = AppTheme.light();

    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF5F7FB));
    expect(theme.cardColor, Colors.white);
    expect(theme.colorScheme.primary, const Color(0xFF1A66F5));
    expect(theme.colorScheme.onSurface, const Color(0xFF111827));
    expect(theme.inputDecorationTheme.enabledBorder, isA<OutlineInputBorder>());
    expect(theme.textTheme.bodyLarge?.color, const Color(0xFF111827));
  });

  test('dark application theme uses dark scaffold and card surfaces', () {
    final theme = AppTheme.dark();

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF0F172A));
    expect(theme.cardColor, const Color(0xFF1E293B));
    expect(theme.colorScheme.onSurface, const Color(0xFFF3F4F6));
  });
  testWidgets('Login explains the local demo mode and all four roles',
      (tester) async {
    final repository = _WidgetAuthRepository();
    final provider = AuthProvider(
      loginUseCase: LoginUseCase(repository),
      registerUserUseCase: RegisterUserUseCase(repository),
      recoverPasswordUseCase: RecoverPasswordUseCase(repository),
      logoutUseCase: LogoutUseCase(repository),
      getCurrentUserUseCase: GetCurrentUserUseCase(repository),
      isDemoMode: true,
    );
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.textContaining('LOCAL DEMO MODE'), findsOneWidget);
    expect(find.text('System Admin'), findsOneWidget);
    expect(find.text('Demo Student'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is TextField &&
                  widget.decoration?.hintText == 'USERNAME.',
            ),
          )
          .controller!
          .text,
      'seble',
    );
    await tester.tap(find.text('Teacher').first);
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is TextField &&
                  widget.decoration?.hintText == 'USERNAME.',
            ),
          )
          .controller!
          .text,
      'teacher_abay',
    );
  });

  testWidgets('Sign up screen displays username guidance and parent role',
      (tester) async {
    final repository = _WidgetAuthRepository();
    final provider = AuthProvider(
      loginUseCase: LoginUseCase(repository),
      registerUserUseCase: RegisterUserUseCase(repository),
      recoverPasswordUseCase: RecoverPasswordUseCase(repository),
      logoutUseCase: LogoutUseCase(repository),
      getCurrentUserUseCase: GetCurrentUserUseCase(repository),
    )..setSelectedRole(UserRole.teacher);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: SignupScreen()),
      ),
    );
    await tester.pump();

    expect(provider.selectedRole, UserRole.student);
    expect(find.text('Register / Sign Up'), findsOneWidget);
    expect(find.text('Parent'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
  });

  testWidgets('quick-launch logs in and switch actor returns to demo login',
      (tester) async {
    late final Directory snapshotDirectory;
    await tester.runAsync(() async {
      snapshotDirectory =
          await Directory.systemTemp.createTemp('saamep-widget-test-');
      await initializeDemoPersistence(directoryPath: snapshotDirectory.path);
    });
    addTearDown(() async {
      await tester.runAsync(
        () => snapshotDirectory.delete(recursive: true),
      );
    });

    final demoRepository = InMemoryDemoRepository();
    final quiz = DemoQuiz(
      id: 'students-tab-test-quiz',
      subject: 'Mathematics',
      grade: 'Grade 8',
      title: 'Chapter 1 check',
      chapter: 'Chapter 1',
      durationMinutes: 5,
      isPublished: false,
      createdAt: DateTime.utc(2025),
      createdBy: 'teacher_abay',
    );
    demoRepository.addQuiz(quiz);
    demoRepository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1',
        prompt: 'What is 1 + 1?',
        options: ['2', '3', '4', '5'],
        correctIndex: 0,
        explanation: 'One plus one is two.',
        quizId: 'students-tab-test-quiz',
      ),
    );
    demoRepository.updateQuiz(
      DemoQuiz(
        id: quiz.id,
        subject: quiz.subject,
        grade: quiz.grade,
        title: quiz.title,
        chapter: quiz.chapter,
        durationMinutes: quiz.durationMinutes,
        isPublished: true,
        createdAt: quiz.createdAt,
        createdBy: quiz.createdBy,
        examType: quiz.examType,
        examYear: quiz.examYear,
        difficulty: quiz.difficulty,
      ),
    );
    demoRepository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: const [1],
      quizId: 'students-tab-test-quiz',
    );
    final authRepository = DemoAuthRepository(
      demoRepository: demoRepository,
    );
    final demoProvider = DemoProvider(repository: demoRepository);
    final adminProvider = AdminProvider(
      repository: DemoAdminRepository(demoRepository),
      sharedStore: demoRepository,
    );
    final appearanceProvider = AppearanceProvider(
      read: (_) async => null,
      write: (_, __) async {},
    );
    final provider = AuthProvider(
      loginUseCase: LoginUseCase(authRepository),
      registerUserUseCase: RegisterUserUseCase(authRepository),
      recoverPasswordUseCase: RecoverPasswordUseCase(authRepository),
      logoutUseCase: LogoutUseCase(authRepository),
      getCurrentUserUseCase: GetCurrentUserUseCase(authRepository),
      isDemoMode: true,
    );
    addTearDown(provider.dispose);
    addTearDown(demoProvider.dispose);
    addTearDown(adminProvider.dispose);
    addTearDown(appearanceProvider.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider.value(value: appearanceProvider),
          ChangeNotifierProvider<DemoProvider?>.value(
            value: demoProvider,
          ),
          ChangeNotifierProvider<AdminProvider?>.value(
            value: adminProvider,
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: const LoginScreen(),
        ),
      ),
    );

    final teacherLaunch = find.text('Demo Teacher');
    await tester.ensureVisible(teacherLaunch);
    await tester.tap(teacherLaunch);
    await tester.pumpAndSettle();
    expect(find.text('Upload Books'), findsOneWidget);
    final teacherTheme = Theme.of(tester.element(find.byType(NavigationBar)));
    expect(teacherTheme.brightness, Brightness.light);
    expect(
      teacherTheme.scaffoldBackgroundColor,
      const Color(0xFFF5F7FB),
    );
    expect(teacherTheme.cardTheme.color, Colors.white);
    expect(
      teacherTheme.textTheme.bodyMedium?.color,
      const Color(0xFF4B5563),
    );
    expect(teacherTheme.textTheme.titleMedium?.color, const Color(0xFF111827));
    expect(teacherTheme.canvasColor, Colors.white);
    expect(
      teacherTheme.inputDecorationTheme.hintStyle?.color,
      const Color(0xFF6B7280),
    );

    await tester.tap(find.text('Analytics').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mastery distribution'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mastery distribution'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('At-Risk Students (< 50%)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('At-Risk Students (< 50%)'), findsOneWidget);
    final analyticsPlanAction =
        find.textContaining('Generate Another Study Plan (UC-06)');
    await tester.scrollUntilVisible(
      analyticsPlanAction,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    final plansBeforeAnalytics = demoRepository.plansFor('seble').length;
    await tester.tap(analyticsPlanAction);
    await tester.pumpAndSettle();
    expect(find.text('Generate personalized study plan'), findsOneWidget);
    await tester.tap(find.text('3 days'));
    await tester.pumpAndSettle();
    expect(
      demoRepository.plansFor('seble').length,
      plansBeforeAnalytics + 1,
    );

    final teacherNavigation = find.byType(NavigationBar).last;
    await tester.tap(
      find.descendant(
        of: teacherNavigation,
        matching: find.text('Students'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Active students'), findsOneWidget);
    expect(find.text('At-Risk (< 50%)'), findsOneWidget);
    final studentName = find.text('Seble Mekonnen').last;
    final studentListScrollable = find
        .ancestor(of: studentName, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      studentName,
      250,
      scrollable: studentListScrollable,
    );
    await tester.drag(studentListScrollable, const Offset(0, -140));
    await tester.pumpAndSettle();
    expect(find.text('Seble Mekonnen'), findsOneWidget);
    await tester.tap(find.text('Seble Mekonnen').last);
    await tester.pumpAndSettle();
    expect(find.text('Student academic performance'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Create / Send Study Plan (UC-06)'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Create / Send Study Plan (UC-06)'), findsOneWidget);
    await tester.tap(find.text('Create / Send Study Plan (UC-06)'));
    await tester.pumpAndSettle();
    expect(find.text('Create personalized study plan'), findsOneWidget);
    await tester.tap(find.text('Send plan'));
    await tester.pumpAndSettle();
    expect(
      demoRepository.plansFor('seble').length,
      greaterThan(1),
    );
    expect(
      InMemoryDemoRepository.restore().plansFor('seble').length,
      demoRepository.plansFor('seble').length,
    );

    await tester.tap(find.byTooltip('Open teacher navigation'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Logout'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Logout').last);
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.text('Logout').last);
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);

    final parentLaunch = find.text('Demo Parent');
    await tester.ensureVisible(parentLaunch);
    await tester.tap(parentLaunch);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Progress').last);
    await tester.pumpAndSettle();
    expect(find.text('Seble Mekonnen’s progress'), findsOneWidget);

    await tester.tap(find.byTooltip('Open parent navigation'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Logout'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Logout').last);
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.text('Logout').last);
    await tester.pumpAndSettle();
    final adminLaunch = find.text('Demo Admin');
    await tester.ensureVisible(adminLaunch);
    await tester.tap(adminLaunch);
    await tester.pumpAndSettle();
    expect(find.text('Admin Panel'), findsOneWidget);
    expect(find.textContaining('System Admin dashboard'), findsNothing);
    expect(
      find.text('Dashboard is not configured for this role.'),
      findsNothing,
    );
    final adminTheme = Theme.of(tester.element(find.byType(NavigationBar)));
    expect(adminTheme.appBarTheme.backgroundColor, const Color(0xFF1C1F26));
    expect(
        adminTheme.navigationBarTheme.backgroundColor, const Color(0xFF1C1F26));
    expect(adminTheme.colorScheme.primary, const Color(0xFFF59E0B));
    expect(adminTheme.cardTheme.elevation, 1);

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Students').last);
    await tester.pumpAndSettle();
    expect(find.text('Name or username'), findsOneWidget);
    expect(find.text('Min average score (%)'), findsOneWidget);
    expect(find.text('Max average score (%)'), findsOneWidget);
    expect(find.text('Reset Filters'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    for (final section in [
      'Students',
      'Parents',
      'Database',
      'Teachers',
      'Settings',
    ]) {
      await tester.tap(find.text(section).last);
      await tester.pumpAndSettle();
      expect(find.text('Admin Panel'), findsOneWidget);
    }
  });
}

class _WidgetAuthRepository implements AuthRepository {
  Never _unconfigured() => throw const AuthServiceFailure();

  @override
  Future<AuthUserEntity> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async =>
      _unconfigured();

  @override
  Future<RegistrationReceiptEntity> register(
    RegistrationEntity request,
  ) async =>
      _unconfigured();

  @override
  Future<RecoveryQuestionEntity> getRecoveryQuestion(String username) async =>
      _unconfigured();

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {
    _unconfigured();
  }

  @override
  Future<AuthUserEntity> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> updateParentProfile({
    required String fullName,
    required String relation,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      _unconfigured();

  @override
  Future<AuthUserEntity?> getCurrentUser() async => null;

  @override
  Future<void> logout() async {}

  @override
  Future<int> syncQueuedRegistrations() async => 0;
}
