import '../../domain/entities/auth_user_entity.dart';

class AuthUserModel extends AuthUserEntity {
  const AuthUserModel({
    required super.id,
    required super.username,
    required super.fullName,
    required super.role,
    required super.status,
    required super.school,
    required super.mustChangePassword,
    super.isOfflineSession,
    super.sessionCacheMinutes,
    super.specialization,
    super.relation,
    super.securityQuestion,
    super.gradeSection,
    super.gender,
    super.preferredLanguage,
    super.parentIdCode,
  });

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    return AuthUserModel(
      id: _string(json, 'id'),
      username: _string(json, 'username'),
      fullName: _string(json, 'fullName'),
      role: _enumValue(UserRole.values, _string(json, 'role'), 'role'),
      status: _accountStatus(_string(json, 'status')),
      school: _string(json, 'school'),
      mustChangePassword: json['mustChangePassword'] == true,
      sessionCacheMinutes: _sessionCacheMinutes(json['sessionCacheMinutes']),
      specialization: json['specialization'] is String
          ? json['specialization'] as String
          : null,
      relation: json['relation'] is String ? json['relation'] as String : null,
      securityQuestion: json['securityQuestion'] is String
          ? json['securityQuestion'] as String
          : null,
      gradeSection: json['gradeSection'] is String
          ? json['gradeSection'] as String
          : null,
      gender: json['gender'] is String ? json['gender'] as String : null,
      preferredLanguage: _preferredLanguage(
        json['preferredLanguage'] ?? json['preferred_language'],
      ),
      parentIdCode: json['parentIdCode'] is String
          ? json['parentIdCode'] as String
          : json['parent_id_code'] is String
              ? json['parent_id_code'] as String
              : null,
    );
  }

  factory AuthUserModel.fromMap(Map<String, Object?> map) {
    return AuthUserModel.fromJson({
      'id': map['user_id'],
      'username': map['username'],
      'fullName': map['full_name'],
      'role': map['role'],
      'status': map['status'],
      'school': map['school'],
      'mustChangePassword': map['must_change_password'] == 1,
      'sessionCacheMinutes': map['session_cache_minutes'],
      'specialization': map['specialization'],
      'relation': map['relation'],
      'gradeSection': map['grade_section'],
      'gender': map['gender'],
      'preferredLanguage': map['preferred_language'],
      'parentIdCode': map['parent_id_code'],
    });
  }

  Map<String, Object?> toMap() => {
        'session_id': 1,
        'user_id': id,
        'username': username,
        'full_name': fullName,
        'role': role.name,
        'status': status.name,
        'school': school,
        'must_change_password': mustChangePassword ? 1 : 0,
        'session_cache_minutes': sessionCacheMinutes,
        'specialization': specialization,
        'relation': relation,
        'grade_section': gradeSection,
        'gender': gender,
        'preferred_language': preferredLanguage,
        'parent_id_code': parentIdCode,
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      };

  AuthUserModel withLanguage(String languageCode) => AuthUserModel(
        id: id,
        username: username,
        fullName: fullName,
        role: role,
        status: status,
        school: school,
        mustChangePassword: mustChangePassword,
        isOfflineSession: isOfflineSession,
        sessionCacheMinutes: sessionCacheMinutes,
        specialization: specialization,
        relation: relation,
        securityQuestion: securityQuestion,
        gradeSection: gradeSection,
        gender: gender,
        preferredLanguage: languageCode,
        parentIdCode: parentIdCode,
      );

  static String _preferredLanguage(Object? value) =>
      value == 'am' ? 'am' : 'en';

  static int _sessionCacheMinutes(Object? value) {
    if (value == null) return 1440;
    if (value is! int || value < 5 || value > 10080) {
      throw const FormatException(
          'Invalid "sessionCacheMinutes" in auth profile.');
    }
    return value;
  }

  static String _string(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('Invalid "$key" in auth profile.');
    }
    return value;
  }

  static T _enumValue<T extends Enum>(
    List<T> values,
    String value,
    String field,
  ) {
    for (final item in values) {
      if (item.name.toLowerCase() == value.toLowerCase()) return item;
    }
    throw FormatException('Unknown $field: $value');
  }

  static AccountStatus _accountStatus(String value) {
    if (value.toLowerCase() == 'blocked') return AccountStatus.suspended;
    return _enumValue(AccountStatus.values, value, 'status');
  }
}
