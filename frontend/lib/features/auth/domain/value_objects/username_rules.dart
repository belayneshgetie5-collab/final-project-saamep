class UsernameRules {
  const UsernameRules._();

  static const minLength = 3;
  static const maxLength = 32;
  static final RegExp _canonicalPattern =
      RegExp(r'^[A-Za-z0-9]+(?:[._-][A-Za-z0-9]+)*$');

  static String normalize(String input) {
    final trimmed = input.trim();
    final withoutLeadingAt =
        trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
    return withoutLeadingAt.toLowerCase();
  }

  static bool isValid(String input) => isValidCanonical(normalize(input));

  static bool isValidCanonical(String username) =>
      username.length >= minLength &&
      username.length <= maxLength &&
      _canonicalPattern.hasMatch(username);
}
