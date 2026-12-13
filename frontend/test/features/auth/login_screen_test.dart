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
import 'package:saamep_frontend/features/auth/presentation/navigation/user_role_presentation.dart';
import 'package:saamep_frontend/features/auth/presentation/providers/auth_provider.dart';
import 'package:saamep_frontend/features/auth/presentation/screens/login_screen.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';

void main() {
  for (final viewport in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets(
        'login language dropdown rerenders without overflow at $viewport',
        (tester) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final auth = _createAuthProvider(isDemoMode: true);
      final language = LanguageController(store: _MemoryLanguageStore());
      addTearDown(auth.dispose);
      addTearDown(language.dispose);

      await tester.pumpWidget(_localizedLoginApp(auth, language));
      await tester.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('login-language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('አማርኛ'));
      await tester.pumpAndSettle();
      expect(find.text('ግባ'), findsOneWidget);
      expect(find.text('ተማሪ'), findsOneWidget);
      expect(find.text('የተማሪ መታወቂያ / ኢሜይል'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('login-language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ENG'));
      await tester.pumpAndSettle();
      expect(find.text('Login'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final role in UserRole.values) {
    testWidgets('quick demo login signs in as ${role.name}', (tester) async {
      final auth = _createAuthProvider(isDemoMode: true);
      addTearDown(auth.dispose);

      await tester.pumpWidget(_loginApp(auth));

      expect(
        find.text('Quick Demo Login (MAU Community School)'),
        findsOneWidget,
      );
      for (final demoRole in UserRole.values) {
        final credentials = AuthProvider.demoCredentialsFor(demoRole);
        expect(find.text(_demoLabel(demoRole)), findsOneWidget);
        expect(
          find.byTooltip(
            'Username: ${credentials.$1}\nPassword: ${credentials.$2}',
          ),
          findsOneWidget,
        );
      }

      final label = _demoLabel(role);
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      expect(auth.user?.role, role);
      expect(find.text('${role.label} Dashboard'), findsOneWidget);
    });

    testWidgets('role-tab demo sign-in opens ${role.name} dashboard',
        (tester) async {
      final auth = _createAuthProvider(isDemoMode: true);
      addTearDown(auth.dispose);

      await tester.pumpWidget(_loginApp(auth));
      await tester.tap(find.text(role.label));

      final credentials = AuthProvider.demoCredentialsFor(role);
      expect(auth.selectedRole, role);
      expect(auth.username, credentials.$1);
      expect(auth.password, credentials.$2);

      await tester.ensureVisible(find.text('Login'));
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();

      expect(auth.user?.role, role);
      expect(find.text('${role.label} Dashboard'), findsOneWidget);
    });
  }

  testWidgets('debug login disables demo buttons when demo auth is off',
      (tester) async {
    final auth = _createAuthProvider(isDemoMode: false);
    addTearDown(auth.dispose);

    await tester.pumpWidget(_loginApp(auth));

    expect(
      find.text('Quick Demo Login (MAU Community School)'),
      findsOneWidget,
    );
    for (final role in UserRole.values) {
      final button = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text(_demoLabel(role)),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(button.onPressed, isNull);
    }
  });

  testWidgets('login layout does not overflow at phone and desktop widths',
      (tester) async {
    final auth = _createAuthProvider(isDemoMode: true);
    addTearDown(auth.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in [
      const Size(360, 800),
      const Size(394, 700),
      const Size(800, 600),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_loginApp(auth));
      expect(tester.takeException(), isNull, reason: 'Viewport: $size');
    }
  });
}

AuthProvider _createAuthProvider({required bool isDemoMode}) {
  final repository = DemoAuthRepository(
    demoRepository: InMemoryDemoRepository(),
  );
  return AuthProvider(
    loginUseCase: LoginUseCase(repository),
    registerUserUseCase: RegisterUserUseCase(repository),
    recoverPasswordUseCase: RecoverPasswordUseCase(repository),
    logoutUseCase: LogoutUseCase(repository),
    getCurrentUserUseCase: GetCurrentUserUseCase(repository),
    isDemoMode: isDemoMode,
  );
}

Widget _loginApp(AuthProvider auth) =>
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: const LoginScreen(),
        routes: {
          for (final role in UserRole.values)
            role.routeName: (_) => Scaffold(
                  body: Text('${role.label} Dashboard'),
                ),
        },
      ),
    );

Widget _localizedLoginApp(
  AuthProvider auth,
  LanguageController language,
) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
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
          home: const LoginScreen(),
        ),
      ),
    );

String _demoLabel(UserRole role) => switch (role) {
      UserRole.student => 'Demo Student',
      UserRole.teacher => 'Demo Teacher',
      UserRole.parent => 'Demo Parent',
      UserRole.admin => 'Demo Admin',
    };

class _MemoryLanguageStore implements LanguagePreferenceStore {
  String? _languageCode;

  @override
  Future<String?> readLanguage() async => _languageCode;

  @override
  Future<void> writeLanguage(String languageCode) async {
    _languageCode = languageCode;
  }
}
