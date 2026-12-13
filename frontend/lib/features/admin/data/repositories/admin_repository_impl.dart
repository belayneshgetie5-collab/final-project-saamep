import '../../../auth/domain/entities/auth_user_entity.dart';
import '../../domain/admin_entities.dart';
import '../../domain/admin_repository.dart';
import '../datasources/admin_remote_datasource.dart';
import '../../../learning/domain/regional_results.dart';
import '../../../../core/learning/grade8_subjects.dart';

class AdminRepositoryImpl
    implements AdminRepository, AdminRegionalResultsRepository {
  const AdminRepositoryImpl({required AdminRemoteDataSource remote})
      : _remote = remote;

  final AdminRemoteDataSource _remote;

  @override
  Future<List<AdminUser>> loadUsers({
    UserRole? role,
    AccountStatus? status,
    String search = '',
  }) async {
    final query = <String, String>{
      if (role != null) 'role': _roleName(role),
      if (status != null) 'status': _statusName(status),
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };
    final rows = _asList(await _remote.get('/admin/users', query: query));
    return rows.map(_userFromJson).toList(growable: false);
  }

  @override
  Future<List<ParentStudentLink>> loadParentStudentLinks() async =>
      _asList(await _remote.get('/admin/parent-student-links'))
          .map(_linkFromJson)
          .toList(growable: false);

  @override
  Future<List<AdminScore>> loadScores({String? studentUserId}) async => _asList(
        await _remote.get(
          '/admin/scores',
          query: {
            if (studentUserId != null) 'studentUserId': studentUserId,
          },
        ),
      ).map(_scoreFromJson).toList(growable: false);

  @override
  Future<AdminAnalytics> loadAnalytics() async =>
      _analyticsFromJson(_asMap(await _remote.get('/admin/analytics')));

  @override
  Future<AdminDatabaseStatus> loadDatabaseStatus() async =>
      _databaseFromJson(_asMap(await _remote.get('/admin/database')));

  @override
  Future<AdminPlatformSettings> loadSettings() async =>
      _settingsFromJson(_asMap(await _remote.get('/admin/settings')));

  @override
  Future<AdminUser> createTeacher({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String department,
  }) async {
    final response = await _remote.post('/admin/users', {
      'fullName': fullName,
      'username': username,
      'email': email,
      'password': password,
      'department': department,
    });
    return _userFromJson(_asMap(response));
  }

  @override
  Future<AdminUser> updateUser({
    required String id,
    required String fullName,
    String? gradeSection,
    String? gender,
    String? department,
  }) async {
    final response = await _remote.put('/admin/users/$id', {
      'fullName': fullName,
      if (gradeSection != null) 'gradeSection': gradeSection,
      if (gender != null) 'gender': gender,
      if (department != null) 'department': department,
    });
    return _userFromJson(_asMap(response));
  }

  @override
  Future<void> setUserStatus(
    String id,
    AccountStatus status, {
    String? gradeSection,
  }) async {
    await _remote.put('/admin/users/$id/approval', {
      'approvalStatus': _statusName(status),
      if (gradeSection != null) 'gradeSection': gradeSection,
    });
  }

  @override
  Future<void> rejectPendingUser(String id) async {
    await _remote.post('/admin/users/$id/reject');
  }

  @override
  Future<void> resetPassword(String id, String newPassword) async {
    await _remote.post('/admin/users/$id/password-reset', {
      'newPassword': newPassword,
    });
  }

  @override
  Future<void> deleteUser(String id) async {
    await _remote.delete('/admin/users/$id');
  }

  @override
  Future<ParentStudentLink> createParentStudentLink({
    required String parentUserId,
    required String studentUserId,
  }) async {
    final response = await _remote.post('/admin/parent-student-links', {
      'parentUserId': parentUserId,
      'studentUserId': studentUserId,
    });
    return _linkFromJson(_asMap(response));
  }

  @override
  Future<void> setLinkStatus(String id, AccountStatus status) async {
    await _remote.put('/admin/parent-student-links/$id/approval', {
      'approvalStatus': _statusName(status),
    });
  }

  @override
  Future<AdminScore> recordScore({
    required String studentUserId,
    required String subject,
    required String assessment,
    required double score,
    required double maximumScore,
  }) async {
    final response = await _remote.post('/admin/scores', {
      'studentUserId': studentUserId,
      'subject': subject,
      'assessment': assessment,
      'score': score,
      'maximumScore': maximumScore,
    });
    return _scoreFromJson(_asMap(response));
  }

  @override
  Future<List<AdminScore>> recordScores(List<AdminScoreDraft> scores) async {
    final response = await _remote.post('/admin/scores/import', {
      'scores': scores
          .map((score) => {
                'studentUserId': score.studentUserId,
                'subject': score.subject,
                'assessment': score.assessment,
                'score': score.score,
                'maximumScore': score.maximumScore,
              })
          .toList(growable: false),
    });
    return _asList(response).map(_scoreFromJson).toList(growable: false);
  }

  @override
  Future<List<AdminRegionalResult>> loadAdminRegionalResults({
    String? examYear,
    String? subject,
    String? section,
    String? status,
  }) async {
    final response = await _remote.get(
      '/api/admin/regional-results',
      query: {
        if (examYear != null) 'year': examYear,
        if (subject != null) 'subject': subject,
        if (section != null && section.isNotEmpty) 'section': section,
        if (status != null)
          'release_status': status == 'pending' ? 'pending_release' : status,
      },
    );
    final payload = response is Map ? response : {'results': response};
    final rows = payload['results'] ??
        payload['records'] ??
        payload['rows'] ??
        payload['data'];
    if (rows is! List) {
      throw const FormatException('Regional result response is invalid.');
    }
    return rows
        .whereType<Map>()
        .map((row) => _regionalResultFromJson(
              row.map((key, value) => MapEntry(key.toString(), value)),
            ))
        .where((result) =>
            isCanonicalRegionalSubject(result.subject) &&
            saamepRegionalExamYears.contains(result.examYear) &&
            result.grade == 8)
        .toList(growable: false);
  }

  @override
  Future<void> publishAdminRegionalResults({
    List<String> ids = const [],
    String? examYear,
    String? subject,
    String? section,
  }) async {
    await _remote.post('/api/admin/regional-results/publish', {
      if (ids.isNotEmpty) 'attemptIds': ids,
      if (ids.isEmpty && examYear != null) 'year': examYear,
      if (ids.isEmpty && subject != null) 'subject': subject,
      if (ids.isEmpty && section != null) 'section': section,
    });
  }

  @override
  Future<void> uploadAdminRegionalResults(
    List<Map<String, Object?>> rows,
  ) async {
    await _remote.post('/api/admin/regional-results/upload', {
      'records': rows
          .map((row) => {
                if (row['student_username'] != null)
                  'username': row['student_username'],
                if (row['username'] != null) 'username': row['username'],
                if (row['roll_no'] != null) 'roll_no': row['roll_no'],
                'subject': row['subject'],
                'score': row['score'],
                'total_questions': row['total_questions'],
                'year': row['exam_year'] ?? row['year'],
              })
          .toList(growable: false),
    });
  }

  @override
  Future<AdminPlatformSettings> saveSettings(
    AdminPlatformSettings settings,
  ) async {
    final response = await _remote.put('/admin/settings', {
      'atRiskThreshold': settings.atRiskThreshold,
      'approvalRequired': settings.approvalRequired,
      'sessionCacheMinutes': settings.sessionCacheMinutes,
    });
    return _settingsFromJson(_asMap(response));
  }

  @override
  Future<AdminBackup> createBackup() async =>
      _backupFromJson(_asMap(await _remote.post('/admin/database/backup')));

  @override
  Future<int> seedDatabase() async {
    final result = _asMap(await _remote.post('/admin/database/seed'));
    return _integer(result['inserted']);
  }

  @override
  Future<int> resetDemoScores() async {
    final result = _asMap(await _remote.post('/admin/database/reset', {
      'confirmation': 'RESET DEMO SCORES',
    }));
    return _integer(result['deleted']);
  }

  @override
  Future<void> refresh() async {
    await _remote.get('/admin/health');
  }
}

AdminUser _userFromJson(Map<String, Object?> json) => AdminUser(
      id: _text(json['id']),
      username: _text(json['username']),
      email: _text(json['email']),
      fullName: _text(json['full_name']),
      role: _role(json['role']),
      status: _status(json['status']),
      school: _text(json['school']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
      gradeSection: _nullableText(json['grade_section']),
      gender: _nullableText(json['gender']),
      proofReference: _nullableText(json['proof_reference']),
      parentId: _nullableText(json['parent_id']),
      mustChangePassword: json['must_change_password'] == true,
      department: _nullableText(json['department']),
      linkedStudentId: _nullableText(json['linked_student_id']),
      linkedStudentUsername: _nullableText(json['linked_student_username']),
    );

ParentStudentLink _linkFromJson(Map<String, Object?> json) => ParentStudentLink(
      id: _text(json['id']),
      parentUserId: _text(json['parent_user_id']),
      parentUsername: _text(json['parent_username']),
      parentFullName: _text(json['parent_full_name']),
      studentUserId: _text(json['student_user_id']),
      studentUsername: _text(json['student_username']),
      studentFullName: _text(json['student_full_name']),
      status: _status(json['status']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
    );

AdminScore _scoreFromJson(Map<String, Object?> json) => AdminScore(
      id: _text(json['id']),
      studentUserId: _text(json['student_user_id']),
      studentUsername: _text(json['student_username']),
      studentFullName: _text(json['student_full_name']),
      subject: _text(json['subject']),
      assessment: _text(json['assessment']),
      score: _decimal(json['score']),
      maximumScore: _decimal(json['maximum_score']),
      percentage: _integer(json['percentage']),
      recordedAt: _date(json['recorded_at']),
      source: _text(json['source']),
    );

AdminAnalytics _analyticsFromJson(Map<String, Object?> json) => AdminAnalytics(
      totalStudents: _integer(json['totalStudents']),
      activeStudents: _integer(json['activeStudents']),
      pendingStudents: _integer(json['pendingStudents']),
      totalTeachers: _integer(json['totalTeachers']),
      totalParents: _integer(json['totalParents']),
      totalAdmins: _integer(json['totalAdmins']),
      platformOnline: json['platformStatus'] == 'Online',
      averageScore: _integer(json['averageScore']),
      excellentPercent: _integer(json['excellentPercent']),
      goodPercent: _integer(json['goodPercent']),
      atRiskPercent: _integer(json['atRiskPercent']),
      scoredStudents: _integer(json['scoredStudents']),
      totalScores: _integer(json['totalScores']),
      genderPerformance: {
        for (final entry in _asMap(json['genderPerformance']).entries)
          entry.key: _integer(entry.value),
      },
    );

AdminPlatformSettings _settingsFromJson(Map<String, Object?> json) =>
    AdminPlatformSettings(
      atRiskThreshold: _integer(json['atRiskThreshold']),
      approvalRequired: _boolean(json['approvalRequired']),
      sessionCacheMinutes: _integer(json['sessionCacheMinutes']),
    );

AdminDatabaseStatus _databaseFromJson(Map<String, Object?> json) {
  final tableRows = _asList(json['tables']);
  final counts = <String, int>{
    for (final row in tableRows)
      _text(row['name']): _integer(row['recordCount']),
  };
  return AdminDatabaseStatus(
    online: json['status'] == 'Online',
    databaseName: _text(json['databaseName']),
    serverTime: _date(json['serverTime']),
    recordCounts: counts,
    lastBackupAt:
        json['lastBackupAt'] == null ? null : _date(json['lastBackupAt']),
  );
}

AdminBackup _backupFromJson(Map<String, Object?> json) => AdminBackup(
      id: _text(json['id']),
      createdAt: _date(json['createdAt']),
      recordCounts: {
        for (final entry in _asMap(json['recordCounts']).entries)
          entry.key: _integer(entry.value),
      },
    );

List<Map<String, Object?>> _asList(Object? value) {
  if (value is! List) {
    throw const FormatException('Expected an admin record list.');
  }
  return value.map(_asMap).toList(growable: false);
}

Map<String, Object?> _asMap(Object? value) {
  if (value is! Map) {
    throw const FormatException('Expected an admin record.');
  }
  return value.map((key, item) => MapEntry(key.toString(), item));
}

String _text(Object? value) {
  if (value is! String || value.isEmpty) {
    throw const FormatException('Required admin data is missing.');
  }
  return value;
}

String? _nullableText(Object? value) => value is String ? value : null;

int _integer(Object? value) {
  final number = value is num ? value : num.tryParse(value?.toString() ?? '');
  if (number == null || !number.isFinite) {
    throw const FormatException('Admin data contains an invalid number.');
  }
  return number.round();
}

double _decimal(Object? value) {
  final number = value is num ? value : num.tryParse(value?.toString() ?? '');
  if (number == null || !number.isFinite) {
    throw const FormatException('Admin data contains an invalid score.');
  }
  return number.toDouble();
}

bool _boolean(Object? value) {
  if (value is! bool) {
    throw const FormatException('Admin setting is invalid.');
  }
  return value;
}

DateTime _date(Object? value) {
  if (value is! String) {
    throw const FormatException('Admin timestamp is missing.');
  }
  final result = DateTime.tryParse(value);
  if (result == null) {
    throw const FormatException('Admin timestamp is invalid.');
  }
  return result;
}

AdminRegionalResult _regionalResultFromJson(Map<String, Object?> row) {
  double number(List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      final parsed =
          value is num ? value.toDouble() : double.tryParse('$value');
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return 0;
  }

  String text(List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value is String && value.isNotEmpty) return value;
    }
    return '';
  }

  DateTime? date(List<String> keys) {
    final value = text(keys);
    return value.isEmpty ? null : DateTime.tryParse(value);
  }

  return AdminRegionalResult(
    id: text(['id', 'resultId']),
    studentName: text(['studentName', 'student_full_name', 'fullName']),
    studentUsername: text(['studentUsername', 'student_username', 'username']),
    rollNo: text(['rollNo', 'roll_no', 'rollNumber']),
    school: text(['school', 'schoolName']),
    section: text(['section', 'gradeSection', 'grade_section']),
    subject: canonicalSaamepSubject(text(['subject'])),
    examYear:
        text(['examYear', 'exam_year', 'year']).replaceAll('ዓ.ም.', 'E.C.'),
    grade: number(['grade', 'studentGrade', 'student_grade']).roundOrDefault(8),
    score: number(['score']),
    totalQuestions: number(['totalQuestions', 'total_questions', 'total']),
    status: switch (
        text(['release_status', 'releaseStatus', 'status']).toLowerCase()) {
      'published' => 'published',
      'pending_release' || 'pending' => 'pending',
      _ => 'pending',
    },
    submittedAt: date(['submittedAt', 'submitted_at', 'completed_at']),
    publishedAt: date(['publishedAt', 'published_at']),
  );
}

extension on double {
  int roundOrDefault(int fallback) => this == 0 ? fallback : round();
}

UserRole _role(Object? value) => switch (_text(value).toLowerCase()) {
      'student' => UserRole.student,
      'teacher' => UserRole.teacher,
      'parent' => UserRole.parent,
      'admin' => UserRole.admin,
      _ => throw const FormatException('Unknown account role.'),
    };

AccountStatus _status(Object? value) => switch (_text(value).toLowerCase()) {
      'pending' => AccountStatus.pending,
      'active' => AccountStatus.active,
      'suspended' || 'blocked' => AccountStatus.suspended,
      _ => throw const FormatException('Unknown account status.'),
    };

String _roleName(UserRole role) => switch (role) {
      UserRole.student => 'Student',
      UserRole.teacher => 'Teacher',
      UserRole.parent => 'Parent',
      UserRole.admin => 'Admin',
    };

String _statusName(AccountStatus status) => switch (status) {
      AccountStatus.pending => 'Pending',
      AccountStatus.active => 'Active',
      AccountStatus.suspended => 'Suspended',
    };
