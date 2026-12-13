import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:saamep_frontend/core/localization/app_localizations.dart';
import 'package:saamep_frontend/core/localization/language_controller.dart';
import 'package:saamep_frontend/core/localization/language_selector.dart';

void main() {
  test('localizes error prefixes while preserving diagnostic details', () {
    expect(
      const AppLocalizations('am')
          .text('Credential setup failed: connection timed out'),
      'የመለያ መረጃ ማዘጋጀት አልተሳካም: connection timed out',
    );
  });

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('language selector persists and rerenders at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = _MemoryLanguageStore();
      final controller = LanguageController(store: store);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: controller,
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
              builder: (context, child) => Column(
                children: [
                  const GlobalLanguageBar(),
                  Expanded(child: child ?? const SizedBox.shrink()),
                ],
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(child: Text(context.tr('Login'))),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Login'), findsOneWidget);
      expect(find.byKey(const ValueKey('language-dropdown')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-option-am')));
      await tester.pumpAndSettle();

      expect(store.languageCode, 'am');
      expect(find.text('ግባ'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('English'), findsOneWidget);
      expect(find.text('አማርኛ'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('language-option-en')));
      await tester.pumpAndSettle();

      expect(store.languageCode, 'en');
      expect(find.text('Login'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _MemoryLanguageStore implements LanguagePreferenceStore {
  String? languageCode;

  @override
  Future<String?> readLanguage() async => languageCode;

  @override
  Future<void> writeLanguage(String languageCode) async {
    this.languageCode = languageCode;
  }
}
