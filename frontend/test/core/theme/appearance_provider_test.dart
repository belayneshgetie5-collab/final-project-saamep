import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/theme/appearance_provider.dart';

void main() {
  test('appearance preferences persist and reload for the next app session',
      () async {
    final saved = <String, String>{};
    final provider = AppearanceProvider(
      read: (key) async => saved[key],
      write: (key, value) async {
        saved[key] = value;
      },
    );

    await provider.setDarkMode(true);
    await provider.setHighContrast(true);

    expect(jsonDecode(saved.values.single), {
      'darkMode': true,
      'highContrast': true,
    });

    final restored = AppearanceProvider(
      read: (key) async => saved[key],
      write: (key, value) async {
        saved[key] = value;
      },
    );
    await restored.load();
    expect(restored.darkMode, isTrue);
    expect(restored.highContrast, isTrue);
    provider.dispose();
    restored.dispose();
  });

  test('a failed preference write rolls back and reports the failure',
      () async {
    final provider = AppearanceProvider(
      read: (_) async => null,
      write: (_, __) async => throw StateError('storage unavailable'),
    );

    await expectLater(provider.setDarkMode(true), throwsStateError);
    expect(provider.darkMode, isFalse);
    provider.dispose();
  });
}
