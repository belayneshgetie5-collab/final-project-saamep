class AppConstants {
  const AppConstants._();

  static const appName = 'SAAMEP';
  static const schoolName = 'MAU Community School';
  static const subtitle =
      'Smart Android Application for Ministry Exam Preparation';
  static const gradeLevels = <int>[8];
  static const defaultGrade = 'Grade 8';
  static const apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const legacyApiBaseUrl =
      String.fromEnvironment('SAAMEP_API_BASE_URL');
  static const apiBaseUrl = apiBaseUrlOverride != ''
      ? apiBaseUrlOverride
      : legacyApiBaseUrl != ''
          ? legacyApiBaseUrl
          : 'http://localhost:3000';

  static bool shouldEnableLocalDemoMode({
    required bool debugBuild,
    required bool web,
    required bool firebaseConfigured,
    required String demoModeSetting,
  }) {
    if (!debugBuild) return false;
    if (demoModeSetting == 'true') return true;
    return demoModeSetting != 'false' && web && !firebaseConfigured;
  }

  static String normalizeGrade(String? value) {
    final match = RegExp(
      r'\b(?:grade|year)\s*(8)\b',
      caseSensitive: false,
    ).firstMatch(value ?? '');
    if (match == null) return defaultGrade;
    final grade = int.parse(match.group(1)!);
    return gradeLevels.contains(grade) ? gradeLabel(grade) : defaultGrade;
  }

  static String gradeLabel(int grade) => 'Grade $grade';

  static int gradeLevel(String? value) =>
      int.parse(normalizeGrade(value).split(' ').last);

  static bool isGradeSection(String value) => RegExp(
        r'^(?:grade|year)\s*8(?:\s*(?:/|,|-)?\s*section\s*[a-z0-9]+)?$',
        caseSensitive: false,
      ).hasMatch(value);
}
