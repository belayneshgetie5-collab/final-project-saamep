import 'dart:convert';

import 'package:saamep_frontend/core/constants/app_constants.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';

import '../../domain/admin_entities.dart';
import '../../domain/admin_repository.dart';

class DemoAdminRepository implements AdminRepository {
  DemoAdminRepository(this._demo) {
    _restoreSnapshot();
  }

  static const _snapshotKey = 'saamep_local_demo_admin_state_v1';
  final InMemoryDemoRepository _demo;
  final List<AdminScore> _seedScores = [];
  final List<AdminScore> _manualScores = [];
  final Map<String, String> _departments = {};
  final Map<String, String> _emails = {};
  final Map<String, String> _genders = {};
  AdminPlatformSettings _settings = const AdminPlatformSettings(
    atRiskThreshold: 50,
    approvalRequired: true,
    sessionCacheMinutes: 1440,
  );
  int _backupCount = 0;
  DateTime? _lastBackupAt;

  @override
  Future<List<AdminUser>> loadUsers({
    UserRole? role,
    AccountStatus? status,
    String search = '',
  }) async {
    final normalizedSearch = search.trim().toLowerCase();
    return _demo.accounts
        .map(_toAdminUser)
        .where(
          (user) =>
              (role == null || user.role == role) &&
              (status == null || user.status == status) &&
              (normalizedSearch.isEmpty ||
                  user.fullName.toLowerCase().contains(normalizedSearch) ||
                  user.username.toLowerCase().contains(normalizedSearch)),
        )
        .toList(growable: false);
  }

  @override
  Future<List<ParentStudentLink>> loadParentStudentLinks() async {
    final accountsByUsername = {
      for (final account in _demo.accounts) account.user.username: account,
    };
    final links = <ParentStudentLink>[];
    for (final link in _demo.parentLinks) {
      final parent = accountsByUsername[link.parentUsername];
      final student = accountsByUsername[link.studentUsername];
      if (parent == null) continue;
      if (student == null) continue;
      links.add(
        ParentStudentLink(
          id: link.id,
          parentUserId: parent.user.id,
          parentUsername: parent.user.username,
          parentFullName: parent.user.fullName,
          studentUserId: student.user.id,
          studentUsername: student.user.username,
          studentFullName: student.user.fullName,
          status: link.status,
          createdAt: link.createdAt,
          updatedAt: DateTime.now(),
        ),
      );
    }
    return links;
  }

  @override
  Future<List<AdminScore>> loadScores({String? studentUserId}) async {
    final byUsername = {
      for (final account in _demo.accounts) account.user.username: account,
    };
    final quizScores = <AdminScore>[];
    for (final result in _demo.quizResults.indexed) {
      final account = byUsername[result.$2.username];
      if (account == null) continue;
      quizScores.add(
        AdminScore(
          id: 'quiz-${result.$1}-${result.$2.username}',
          studentUserId: account.user.id,
          studentUsername: account.user.username,
          studentFullName: account.user.fullName,
          subject: result.$2.subject,
          assessment: 'Ministry Exam practice',
          score: result.$2.score.toDouble(),
          maximumScore: result.$2.total.toDouble(),
          percentage: result.$2.percentage,
          recordedAt: result.$2.completedAt,
          source: 'quiz',
        ),
      );
    }
    final scores = [..._seedScores, ..._manualScores, ...quizScores]
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return scores
        .where((score) =>
            studentUserId == null || score.studentUserId == studentUserId)
        .toList(growable: false);
  }

  @override
  Future<AdminAnalytics> loadAnalytics() async {
    final users = _demo.accounts;
    final scores = (await loadScores())
        .where((score) => score.source == 'quiz')
        .toList(growable: false);
    final byStudent = <String, List<AdminScore>>{};
    for (final score in scores) {
      byStudent.putIfAbsent(score.studentUserId, () => []).add(score);
    }
    final averages = byStudent.values.map((items) {
      return items.map((item) => item.percentage).reduce((a, b) => a + b) /
          items.length;
    }).toList();
    final atRisk =
        averages.where((value) => value < _settings.atRiskThreshold).length;
    final excellent = averages
        .where((value) => value >= 80 && value >= _settings.atRiskThreshold)
        .length;
    final good = averages.length - excellent - atRisk;
    final genderScores = <String, List<int>>{};
    for (final score in scores) {
      final account = _accountById(score.studentUserId);
      final gender = _genders[account.user.id] ??
          account.gender ??
          'Not reported';
      genderScores.putIfAbsent(gender, () => []).add(score.percentage);
    }
    int percent(int count) =>
        averages.isEmpty ? 0 : (100 * count / averages.length).round();
    return AdminAnalytics(
      totalStudents:
          users.where((item) => item.user.role == UserRole.student).length,
      activeStudents: users
          .where((item) =>
              item.user.role == UserRole.student &&
              item.user.status == AccountStatus.active)
          .length,
      pendingStudents: users
          .where((item) =>
              item.user.role == UserRole.student &&
              item.user.status == AccountStatus.pending)
          .length,
      totalTeachers:
          users.where((item) => item.user.role == UserRole.teacher).length,
      totalParents:
          users.where((item) => item.user.role == UserRole.parent).length,
      totalAdmins:
          users.where((item) => item.user.role == UserRole.admin).length,
      platformOnline: true,
      averageScore: scores.isEmpty
          ? 0
          : (scores.map((item) => item.percentage).reduce((a, b) => a + b) /
                  scores.length)
              .round(),
      excellentPercent: percent(excellent),
      goodPercent: percent(good),
      atRiskPercent: percent(atRisk),
      scoredStudents: averages.length,
      totalScores: scores.length,
      genderPerformance: {
        for (final entry in genderScores.entries)
          entry.key: (entry.value.reduce((left, right) => left + right) /
                  entry.value.length)
              .round(),
      },
    );
  }

  @override
  Future<AdminDatabaseStatus> loadDatabaseStatus() async {
    final users = _demo.accounts;
    final links = await loadParentStudentLinks();
    final scores = await loadScores();
    return AdminDatabaseStatus(
      online: true,
      databaseName: 'Local persistent demo store',
      serverTime: DateTime.now(),
      recordCounts: {
        'users': users.length,
        'student_profiles':
            users.where((item) => item.user.role == UserRole.student).length,
        'teacher_profiles':
            users.where((item) => item.user.role == UserRole.teacher).length,
        'parent_profiles':
            users.where((item) => item.user.role == UserRole.parent).length,
        'parent_student_links': links.length,
        'student_scores': scores.length,
        'platform_settings': 1,
        'admin_backups': _backupCount,
      },
      lastBackupAt: _lastBackupAt,
    );
  }

  @override
  Future<AdminPlatformSettings> loadSettings() async => _settings;

  @override
  Future<AdminUser> createTeacher({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String department,
  }) async {
    final account = _demo.createTeacher(
      fullName: fullName,
      username: username,
      password: password,
      mustChangePassword: true,
    );
    _emails[account.user.id] = email.trim().toLowerCase();
    _departments[account.user.id] = department;
    _persistSnapshot();
    return _toAdminUser(account);
  }

  @override
  Future<AdminUser> updateUser({
    required String id,
    required String fullName,
    String? gradeSection,
    String? gender,
    String? department,
  }) async {
    final account = _accountById(id);
    if (account.user.role == UserRole.student &&
        gradeSection != null &&
        !AppConstants.isGradeSection(gradeSection)) {
      throw StateError('Enter a valid Admin-assigned grade and section.');
    }
    final updated = _demo.updateAccountProfile(
      username: account.user.username,
      fullName: fullName,
      gradeSection: gradeSection,
      verifyGrade: gradeSection != null,
    );
    if (gender != null) _genders[id] = gender;
    if (department != null) _departments[id] = department;
    _persistSnapshot();
    return _toAdminUser(updated);
  }

  @override
  Future<void> setUserStatus(
    String id,
    AccountStatus status, {
    String? gradeSection,
  }) async {
    final account = _accountById(id);
    if (status == AccountStatus.active &&
        account.user.status == AccountStatus.pending &&
        account.user.role == UserRole.student &&
        (gradeSection == null ||
            !AppConstants.isGradeSection(gradeSection))) {
      throw StateError(
        'A System Admin must confirm the student grade and section before approval.',
      );
    }
    if (gradeSection != null) {
      await updateUser(
        id: id,
        fullName: account.user.fullName,
        gradeSection: gradeSection,
      );
    }
    _demo.setAccountStatus(_accountById(id).user.username, status);
    _persistSnapshot();
  }

  @override
  Future<void> rejectPendingUser(String id) async {
    final account = _accountById(id);
    if (account.user.status != AccountStatus.pending) {
      throw StateError('Only pending registrations can be rejected.');
    }
    await deleteUser(id);
  }

  @override
  Future<void> resetPassword(String id, String newPassword) async {
    if (newPassword.length < 12) {
      throw StateError(
          'The temporary password must be at least 12 characters.');
    }
    _demo.resetPassword(_accountById(id).user.username, newPassword);
    _persistSnapshot();
  }

  @override
  Future<void> deleteUser(String id) async {
    final account = _accountById(id);
    _demo.deleteAccount(account.user.username);
    _manualScores.removeWhere((score) => score.studentUserId == id);
    _seedScores.removeWhere((score) => score.studentUserId == id);
    _departments.remove(id);
    _genders.remove(id);
    _persistSnapshot();
  }

  @override
  Future<ParentStudentLink> createParentStudentLink({
    required String parentUserId,
    required String studentUserId,
  }) async {
    final parent = _accountById(parentUserId);
    final student = _accountById(studentUserId);
    if (parent.user.role != UserRole.parent ||
        student.user.role != UserRole.student ||
        parent.user.school != student.user.school) {
      throw StateError('Select a Parent and Student at the same school.');
    }
    final link = _demo.requestParentLink(
      parentUsername: parent.user.username,
      studentUsername: student.user.username,
    );
    _persistSnapshot();
    return ParentStudentLink(
      id: link.id,
      parentUserId: parent.user.id,
      parentUsername: parent.user.username,
      parentFullName: parent.user.fullName,
      studentUserId: student.user.id,
      studentUsername: student.user.username,
      studentFullName: student.user.fullName,
      status: link.status,
      createdAt: link.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> setLinkStatus(String id, AccountStatus status) async {
    _demo.setParentLinkStatus(id, status);
    _persistSnapshot();
  }

  @override
  Future<AdminScore> recordScore({
    required String studentUserId,
    required String subject,
    required String assessment,
    required double score,
    required double maximumScore,
  }) async {
    final student = _accountById(studentUserId);
    if (student.user.role != UserRole.student || score > maximumScore) {
      throw StateError('Choose a student and a valid score.');
    }
    final item = AdminScore(
      id: 'score-${DateTime.now().microsecondsSinceEpoch}',
      studentUserId: studentUserId,
      studentUsername: student.user.username,
      studentFullName: student.user.fullName,
      subject: subject,
      assessment: assessment,
      score: score,
      maximumScore: maximumScore,
      percentage: (score / maximumScore * 100).round(),
      recordedAt: DateTime.now(),
      source: 'teacher',
    );
    _manualScores.add(item);
    _persistSnapshot();
    return item;
  }

  @override
  Future<List<AdminScore>> recordScores(List<AdminScoreDraft> scores) async {
    for (final score in scores) {
      final student = _accountById(score.studentUserId);
      if (student.user.role != UserRole.student ||
          student.user.status != AccountStatus.active ||
          score.maximumScore <= 0 ||
          score.score < 0 ||
          score.score > score.maximumScore) {
        throw StateError(
            'CSV upload contains an invalid active student score.');
      }
    }
    final saved = <AdminScore>[];
    for (final score in scores) {
      saved.add(
        await recordScore(
          studentUserId: score.studentUserId,
          subject: score.subject,
          assessment: score.assessment,
          score: score.score,
          maximumScore: score.maximumScore,
        ),
      );
    }
    _persistSnapshot();
    return saved;
  }

  @override
  Future<AdminPlatformSettings> saveSettings(
    AdminPlatformSettings settings,
  ) async {
    _settings = settings;
    _demo.approvalRequired = settings.approvalRequired;
    _demo.atRiskThreshold = settings.atRiskThreshold;
    _demo.updateSessionCacheMinutes(settings.sessionCacheMinutes);
    _persistSnapshot();
    return _settings;
  }

  @override
  Future<AdminBackup> createBackup() async {
    _backupCount++;
    _lastBackupAt = DateTime.now();
    _persistSnapshot();
    final status = await loadDatabaseStatus();
    return AdminBackup(
      id: 'local-backup-$_backupCount',
      createdAt: _lastBackupAt!,
      recordCounts: status.recordCounts,
    );
  }

  @override
  Future<int> seedDatabase() async {
    final existing = await loadScores();
    if (existing.isNotEmpty) return 0;
    var inserted = 0;
    for (final account in _demo.accounts.where(
      (item) => item.user.role == UserRole.student,
    )) {
      for (final sample in const [
        ('Mathematics', 78.0),
        ('General Science', 64.0),
        ('English', 86.0),
      ]) {
        _seedScores.add(
          AdminScore(
            id: 'seed-${account.user.id}-${sample.$1}',
            studentUserId: account.user.id,
            studentUsername: account.user.username,
            studentFullName: account.user.fullName,
            subject: sample.$1,
            assessment: 'Initial diagnostic',
            score: sample.$2,
            maximumScore: 100,
            percentage: sample.$2.round(),
            recordedAt: DateTime.now(),
            source: 'demo_seed',
          ),
        );
        inserted++;
      }
    }
    _persistSnapshot();
    return inserted;
  }

  @override
  Future<int> resetDemoScores() async {
    final count = _seedScores.length;
    _seedScores.clear();
    _persistSnapshot();
    return count;
  }

  @override
  Future<void> refresh() async {
    await Future.wait<Object>([
      loadUsers(),
      loadParentStudentLinks(),
      loadScores(),
      loadAnalytics(),
      loadDatabaseStatus(),
      loadSettings(),
    ]);
  }

  AdminUser _toAdminUser(DemoAccount account) {
    final user = account.user;
    return AdminUser(
      id: user.id,
      username: user.username,
      email: _emails[user.id] ??
          _demo.registrationDetailsFor(user.username).email,
      fullName: user.fullName,
      role: user.role,
      status: user.status,
      school: user.school,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      gradeSection: account.gradeSection,
      gender: _genders[user.id] ?? account.gender,
      proofReference:
          _demo.registrationDetailsFor(user.username).proofReference,
      parentId: _demo.registrationDetailsFor(user.username).parentId,
      mustChangePassword: user.mustChangePassword,
      department: _departments[user.id],
      linkedStudentUsername: _demo
              .registrationDetailsFor(user.username)
              .linkedStudentUsername ??
          account.linkedStudentUsername,
    );
  }

  DemoAccount _accountById(String id) {
    return _demo.accounts.firstWhere(
      (account) => account.user.id == id,
      orElse: () => throw StateError('The selected account no longer exists.'),
    );
  }

  void _persistSnapshot() {
    writeDemoSnapshot(
      _snapshotKey,
      jsonEncode({
        'version': 1,
        'settings': {
          'atRiskThreshold': _settings.atRiskThreshold,
          'approvalRequired': _settings.approvalRequired,
          'sessionCacheMinutes': _settings.sessionCacheMinutes,
        },
        'seedScores': _seedScores.map(_scoreToJson).toList(),
        'manualScores': _manualScores.map(_scoreToJson).toList(),
        'departments': _departments,
        'genders': _genders,
        'backupCount': _backupCount,
        'lastBackupAt': _lastBackupAt?.toIso8601String(),
      }),
    );
  }

  void _restoreSnapshot() {
    final raw = readDemoSnapshot(_snapshotKey);
    if (raw == null) return;
    final snapshot = _map(jsonDecode(raw));
    if (snapshot['version'] != 1) {
      throw const FormatException(
        'The local demo admin snapshot version is unsupported.',
      );
    }
    final settings = _map(snapshot['settings']);
    _settings = AdminPlatformSettings(
      atRiskThreshold: _integer(settings['atRiskThreshold']),
      approvalRequired: _boolean(settings['approvalRequired']),
      sessionCacheMinutes: _integer(settings['sessionCacheMinutes']),
    );
    _demo.approvalRequired = _settings.approvalRequired;
    _demo.atRiskThreshold = _settings.atRiskThreshold;
    _demo.updateSessionCacheMinutes(_settings.sessionCacheMinutes);
    _seedScores
      ..clear()
      ..addAll(_list(snapshot['seedScores'])
          .map((item) => _scoreFromJson(_map(item))));
    _manualScores
      ..clear()
      ..addAll(_list(snapshot['manualScores'])
          .map((item) => _scoreFromJson(_map(item))));
    _departments
      ..clear()
      ..addAll(_stringMap(snapshot['departments']));
    _genders
      ..clear()
      ..addAll(_stringMap(snapshot['genders']));
    _backupCount = _integer(snapshot['backupCount']);
    final backupAt = snapshot['lastBackupAt'];
    _lastBackupAt = backupAt == null ? null : _date(backupAt);
  }

  Map<String, Object?> _scoreToJson(AdminScore score) => {
        'id': score.id,
        'studentUserId': score.studentUserId,
        'studentUsername': score.studentUsername,
        'studentFullName': score.studentFullName,
        'subject': score.subject,
        'assessment': score.assessment,
        'score': score.score,
        'maximumScore': score.maximumScore,
        'percentage': score.percentage,
        'recordedAt': score.recordedAt.toIso8601String(),
        'source': score.source,
      };

  AdminScore _scoreFromJson(Map<String, Object?> row) => AdminScore(
        id: _text(row['id']),
        studentUserId: _text(row['studentUserId']),
        studentUsername: _text(row['studentUsername']),
        studentFullName: _text(row['studentFullName']),
        subject: _text(row['subject']),
        assessment: _text(row['assessment']),
        score: _number(row['score']),
        maximumScore: _number(row['maximumScore']),
        percentage: _integer(row['percentage']),
        recordedAt: _date(row['recordedAt']),
        source: _text(row['source']),
      );

  Map<String, String> _stringMap(Object? value) => _map(value).map(
        (key, item) => MapEntry(key, _text(item)),
      );

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('The local demo admin snapshot is invalid.');
  }

  List<Object?> _list(Object? value) {
    if (value is List) return value.cast<Object?>();
    throw const FormatException(
        'The local demo admin snapshot list is invalid.');
  }

  String _text(Object? value) {
    if (value is String) return value;
    throw const FormatException(
        'The local demo admin snapshot text is invalid.');
  }

  int _integer(Object? value) {
    if (value is int) return value;
    throw const FormatException(
        'The local demo admin snapshot integer is invalid.');
  }

  double _number(Object? value) {
    if (value is num) return value.toDouble();
    throw const FormatException(
        'The local demo admin snapshot number is invalid.');
  }

  bool _boolean(Object? value) {
    if (value is bool) return value;
    throw const FormatException(
        'The local demo admin snapshot flag is invalid.');
  }

  DateTime _date(Object? value) {
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }
    throw const FormatException(
        'The local demo admin snapshot date is invalid.');
  }
}
