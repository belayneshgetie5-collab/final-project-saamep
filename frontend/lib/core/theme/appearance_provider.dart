import 'dart:convert';

import 'package:flutter/foundation.dart';

typedef PreferenceReader = Future<String?> Function(String key);
typedef PreferenceWriter = Future<void> Function(String key, String value);

class AppearanceProvider extends ChangeNotifier {
  AppearanceProvider({
    required PreferenceReader read,
    required PreferenceWriter write,
  })  : _read = read,
        _write = write;

  static const _storageKey = 'appearance_preferences_v1';
  final PreferenceReader _read;
  final PreferenceWriter _write;
  bool _darkMode = false;
  bool _highContrast = false;

  bool get darkMode => _darkMode;
  bool get highContrast => _highContrast;

  Future<void> load() async {
    final raw = await _read(_storageKey);
    if (raw == null) return;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['darkMode'] is! bool ||
        decoded['highContrast'] is! bool) {
      throw const FormatException('Saved appearance preferences are invalid.');
    }
    _darkMode = decoded['darkMode'] as bool;
    _highContrast = decoded['highContrast'] as bool;
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) =>
      _update(darkMode: value, highContrast: _highContrast);

  Future<void> setHighContrast(bool value) =>
      _update(darkMode: _darkMode, highContrast: value);

  Future<void> _update({
    required bool darkMode,
    required bool highContrast,
  }) async {
    final previousDarkMode = _darkMode;
    final previousHighContrast = _highContrast;
    _darkMode = darkMode;
    _highContrast = highContrast;
    notifyListeners();
    try {
      await _write(
        _storageKey,
        jsonEncode({
          'darkMode': _darkMode,
          'highContrast': _highContrast,
        }),
      );
    } catch (_) {
      _darkMode = previousDarkMode;
      _highContrast = previousHighContrast;
      notifyListeners();
      rethrow;
    }
  }
}
