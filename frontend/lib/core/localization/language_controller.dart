import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class LanguagePreferenceStore {
  Future<String?> readLanguage();
  Future<void> writeLanguage(String languageCode);
}

class SharedPreferencesLanguageStore implements LanguagePreferenceStore {
  static const _key = 'saamep_preferred_language';

  @override
  Future<String?> readLanguage() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> writeLanguage(String languageCode) async {
    final saved =
        await (await SharedPreferences.getInstance()).setString(_key, languageCode);
    if (!saved) throw StateError('Could not save the selected language.');
  }
}

class LanguageController extends ChangeNotifier {
  LanguageController({
    required LanguagePreferenceStore store,
    Future<void> Function(String languageCode)? persistForUser,
  })  : _store = store,
        _persistForUser = persistForUser;

  final LanguagePreferenceStore _store;
  Future<void> Function(String languageCode)? _persistForUser;
  String _languageCode = 'en';

  String get languageCode => _languageCode;

  void setUserPreferencePersister(
    Future<void> Function(String languageCode)? persistForUser,
  ) {
    _persistForUser = persistForUser;
  }

  Future<void> load() async {
    final saved = await _store.readLanguage();
    if (saved == 'en' || saved == 'am') {
      _languageCode = saved!;
      notifyListeners();
    }
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'am') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    if (_languageCode == languageCode) return;
    _languageCode = languageCode;
    notifyListeners();
    await _store.writeLanguage(languageCode);
    await _persistForUser?.call(languageCode);
  }

  Future<void> applyAuthenticatedPreference(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'am') return;
    _languageCode = languageCode;
    notifyListeners();
    await _store.writeLanguage(languageCode);
  }
}
