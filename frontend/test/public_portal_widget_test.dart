import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/app/app_router.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';
import 'package:saamep_frontend/features/public_portal/public_portal.dart';

void main() {
  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('portal overview is responsive at $size', (tester) async {
      _setTestSize(tester, size);
      await _mountPortal(tester, const PublicPortalOverviewScreen());

      expect(
        find.text(
            'Grade 8 Ministry Exam Preparation Built for Ethiopian Schools'),
        findsOneWidget,
      );
      await tester.drag(
        find.byType(CustomScrollView),
        Offset(0, size.width < 600 ? -1300 : -400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Six Grade 8 Curriculum Subjects'), findsOneWidget);
      for (final subject in const [
        'Mathematics',
        'English',
        'General Science',
        'ሕብረተሰብ',
        'Citizenship',
        'አማርኛ',
      ]) {
        expect(find.text(subject), findsWidgets);
      }

      await tester.enterText(find.byType(TextField).first, 'math');
      await tester.pumpAndSettle();
      expect(find.text('Mathematics'), findsOneWidget);
      expect(find.text('English'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('contact form validates and confirms at $size', (tester) async {
      _setTestSize(tester, size);
      await _mountPortal(tester, const PublicPortalContactUsScreen());

      await tester.ensureVisible(find.text('SEND'));
      await tester.tap(find.text('SEND'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your name'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'A Student');
      await tester.enterText(
          find.byType(TextFormField).at(1), 'student@example.com');
      await tester.enterText(
          find.byType(TextFormField).at(2), 'Please contact me.');
      await tester.ensureVisible(find.text('SEND'));
      await tester.tap(find.text('SEND'));
      await tester.pumpAndSettle();
      expect(
        find.text('Thank you. Your inquiry has been recorded.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('overview menu, language and theme controls work',
      (tester) async {
    _setTestSize(tester, const Size(1280, 800));
    final providers = await _portalProviders();
    await tester.pumpWidget(
      _PortalTestApp(
        providers: providers,
        home: const PublicPortalOverviewScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('portal-menu-subjects')));
    await tester.pumpAndSettle();
    expect(find.text('Textbooks & Reading'), findsOneWidget);
    await tester.tap(find.text('Explore About SAAMEP'));
    await tester.pumpAndSettle();
    expect(find.text('About SAAMEP'), findsOneWidget);

    Navigator.of(tester.element(find.text('About SAAMEP'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('portal-language-toggle')));
    await tester.pumpAndSettle();
    expect(providers.language.languageCode, 'am');
    expect(find.text('ስድስቱ የ8ኛ ክፍል ትምህርቶች'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('portal-theme-toggle')));
    await tester.pumpAndSettle();
    expect(providers.appearance.darkMode, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('apps and contact portal routes render their primary content',
      (tester) async {
    _setTestSize(tester, const Size(390, 844));
    await _mountPortal(tester, const PublicPortalAppsScreen());

    expect(find.text('SAAMEP Grade 8 Mobile'), findsOneWidget);
    await tester.ensureVisible(find.text('Download Android APK'));
    await tester.tap(find.text('Download Android APK').first);
    await tester.pumpAndSettle();
    expect(find.text('Android installation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _setTestSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _mountPortal(WidgetTester tester, Widget home) async {
  final providers = await _portalProviders();
  await tester.pumpWidget(_PortalTestApp(providers: providers, home: home));
  await tester.pumpAndSettle();
}

Future<_PortalProviders> _portalProviders() async {
  final language = LanguageController(store: _MemoryLanguageStore());
  final appearance = AppearanceProvider(
    read: (_) async => null,
    write: (_, __) async {},
  );
  return _PortalProviders(language: language, appearance: appearance);
}

class _PortalProviders {
  const _PortalProviders({required this.language, required this.appearance});

  final LanguageController language;
  final AppearanceProvider appearance;
}

class _PortalTestApp extends StatelessWidget {
  const _PortalTestApp({required this.providers, required this.home});

  final _PortalProviders providers;
  final Widget home;

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider<LanguageController>.value(
            value: providers.language,
          ),
          ChangeNotifierProvider<AppearanceProvider>.value(
            value: providers.appearance,
          ),
        ],
        child: Consumer2<LanguageController, AppearanceProvider>(
          builder: (context, language, appearance, _) => MaterialApp(
            locale: Locale(language.languageCode),
            supportedLocales: const [Locale('en'), Locale('am')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              colorScheme:
                  ColorScheme.fromSeed(seedColor: const Color(0xFF168A48)),
            ),
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF168A48),
                brightness: Brightness.dark,
              ),
            ),
            themeMode: appearance.darkMode ? ThemeMode.dark : ThemeMode.light,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: home,
          ),
        ),
      );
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
