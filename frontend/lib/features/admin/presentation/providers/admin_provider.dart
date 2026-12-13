import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/admin_entities.dart';
import '../../domain/admin_repository.dart';
import '../../../auth/domain/entities/auth_user_entity.dart';
import '../../../learning/domain/regional_results.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({
    required AdminRepository repository,
    Listenable? sharedStore,
  })  : _repository = repository,
        _sharedStore = sharedStore {
    _sharedStore?.addListener(_onSharedStoreChanged);
  }

  final AdminRepository _repository;
  final Listenable? _sharedStore;
  List<AdminUser> _users = const [];
  List<ParentStudentLink> _links = const [];
  List<AdminScore> _scores = const [];
  AdminAnalytics? _analytics;
  AdminDatabaseStatus? _database;
  AdminPlatformSettings? _settings;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isImportingScores = false;
  bool _isMutating = false;
  bool _sharedStoreRefreshScheduled = false;
  bool _sharedStoreChangedDuringLoad = false;
  bool _isDisposed = false;
  String? _errorMessage;

  List<AdminUser> get users => _users;
  List<ParentStudentLink> get links => _links;
  List<AdminScore> get scores => _scores;
  AdminAnalytics? get analytics => _analytics;
  AdminDatabaseStatus? get database => _database;
  AdminPlatformSettings? get settings => _settings;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get isImportingScores => _isImportingScores;
  String? get errorMessage => _errorMessage;

  AdminRegionalResultsRepository? get _regionalResultsRepository =>
      _repository is AdminRegionalResultsRepository
          ? _repository as AdminRegionalResultsRepository
          : null;
  bool get canManageRegionalResults => _regionalResultsRepository != null;

  Future<List<AdminRegionalResult>> loadRegionalResults({
    String? examYear,
    String? subject,
    String? section,
    String? status,
  }) async {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      return const [];
    }
    try {
      return await repository.loadAdminRegionalResults(
        examYear: examYear,
        subject: subject,
        section: section,
        status: status,
      );
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> publishRegionalResults({
    List<String> ids = const [],
    String? examYear,
    String? subject,
    String? section,
  }) async {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      throw StateError('Regional result management is unavailable.');
    }
    await _runMutation(() => repository.publishAdminRegionalResults(
          ids: ids,
          examYear: examYear,
          subject: subject,
          section: section,
        ));
  }

  Future<void> uploadRegionalResults(
    List<Map<String, Object?>> rows,
  ) async {
    final repository = _regionalResultsRepository;
    if (repository == null) {
      throw StateError('Regional result management is unavailable.');
    }
    await _runMutation(() => repository.uploadAdminRegionalResults(rows));
  }

  void clearSession() {
    _users = const [];
    _links = const [];
    _scores = const [];
    _analytics = null;
    _database = null;
    _settings = null;
    _errorMessage = null;
    _isLoading = false;
    _isRefreshing = false;
    _isImportingScores = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sharedStore?.removeListener(_onSharedStoreChanged);
    super.dispose();
  }

  void _onSharedStoreChanged() {
    if (_isDisposed || _isMutating || _isRefreshing) return;
    if (_isLoading) {
      _sharedStoreChangedDuringLoad = true;
      return;
    }
    _scheduleSharedStoreRefresh();
  }

  void _scheduleSharedStoreRefresh() {
    if (_sharedStoreRefreshScheduled) return;
    _sharedStoreRefreshScheduled = true;
    scheduleMicrotask(() {
      _sharedStoreRefreshScheduled = false;
      if (_isDisposed) return;
      if (_isMutating || _isRefreshing) return;
      if (_isLoading) {
        _sharedStoreChangedDuringLoad = true;
        return;
      }
      _refreshAfterSharedStoreChange();
    });
  }

  Future<void> _refreshAfterSharedStoreChange() async {
    try {
      await _loadAll();
    } catch (error) {
      _errorMessage = _readableError(error);
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    await _loadAll();
  }

  Future<void> refresh() async {
    _isRefreshing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.refresh();
      await _loadAll();
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      rethrow;
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  List<AdminUser> filteredUsers({
    UserRole? role,
    AccountStatus? status,
    String search = '',
    bool atRiskOnly = false,
    String section = '',
    String? gender,
    int? minimumScore,
    int? maximumScore,
  }) {
    final query = search.trim().toLowerCase();
    final scoreAverages = <String, List<int>>{};
    for (final score in _scores.where((item) => item.source == 'quiz')) {
      scoreAverages
          .putIfAbsent(score.studentUserId, () => [])
          .add(score.percentage);
    }
    final threshold = _settings?.atRiskThreshold ?? 50;
    final normalizedSection = section.trim().toLowerCase();
    final averageScores = <String, double>{
      for (final entry in scoreAverages.entries)
        entry.key: entry.value.reduce((left, right) => left + right) /
            entry.value.length,
    };
    final atRiskIds = scoreAverages.entries
        .where((entry) =>
            entry.value.reduce((left, right) => left + right) /
                entry.value.length <
            threshold)
        .map((entry) => entry.key)
        .toSet();
    return _users.where((user) {
      return (role == null || user.role == role) &&
          (status == null || user.status == status) &&
          (!atRiskOnly || atRiskIds.contains(user.id)) &&
          (normalizedSection.isEmpty ||
              (user.gradeSection ?? '')
                  .toLowerCase()
                  .contains(normalizedSection)) &&
          (gender == null || user.gender == gender) &&
          (minimumScore == null ||
              (averageScores[user.id] ?? 0) >= minimumScore) &&
          (maximumScore == null ||
              (averageScores[user.id] ?? 0) <= maximumScore) &&
          (query.isEmpty ||
              user.fullName.toLowerCase().contains(query) ||
              user.username.toLowerCase().contains(query));
    }).toList(growable: false);
  }

  Future<void> setUserStatus(
    String id,
    AccountStatus status, {
    String? gradeSection,
  }) async {
    await _runMutation(
      () => _repository.setUserStatus(
        id,
        status,
        gradeSection: gradeSection,
      ),
    );
  }

  Future<void> rejectPendingUser(String id) async {
    await _runMutation(() => _repository.rejectPendingUser(id));
  }

  Future<void> resetPassword(String id, String newPassword) async {
    await _runMutation(() => _repository.resetPassword(id, newPassword));
  }

  Future<void> deleteUser(String id) async {
    await _runMutation(() => _repository.deleteUser(id));
  }

  Future<void> updateUser({
    required String id,
    required String fullName,
    String? gradeSection,
    String? gender,
    String? department,
  }) async {
    await _runMutation(
      () => _repository.updateUser(
        id: id,
        fullName: fullName,
        gradeSection: gradeSection,
        gender: gender,
        department: department,
      ),
    );
  }

  Future<void> createTeacher({
    required String fullName,
    required String username,
    required String email,
    required String password,
    required String department,
  }) async {
    await _runMutation(
      () => _repository.createTeacher(
        fullName: fullName,
        username: username,
        email: email,
        password: password,
        department: department,
      ),
    );
  }

  Future<ParentStudentLink> createParentStudentLink({
    required String parentUserId,
    required String studentUserId,
  }) async {
    return _runMutation(
      () => _repository.createParentStudentLink(
        parentUserId: parentUserId,
        studentUserId: studentUserId,
      ),
    );
  }

  Future<void> setLinkStatus(String id, AccountStatus status) async {
    await _runMutation(() => _repository.setLinkStatus(id, status));
  }

  Future<void> recordScore({
    required String studentUserId,
    required String subject,
    required String assessment,
    required double score,
    required double maximumScore,
  }) async {
    await _runMutation(
      () => _repository.recordScore(
        studentUserId: studentUserId,
        subject: subject,
        assessment: assessment,
        score: score,
        maximumScore: maximumScore,
      ),
    );
  }

  Future<int> importScores(List<AdminScoreDraft> scores) async {
    if (scores.isEmpty) return 0;
    var imported = 0;
    _isImportingScores = true;
    _errorMessage = null;
    notifyListeners();
    try {
      imported = (await _repository.recordScores(scores)).length;
      await _loadAll();
      return imported;
    } catch (error) {
      _errorMessage =
          'Imported $imported of ${scores.length} score rows. ${_readableError(error)}';
      notifyListeners();
      throw StateError(_errorMessage!);
    } finally {
      _isImportingScores = false;
      notifyListeners();
    }
  }

  Future<void> saveSettings(AdminPlatformSettings settings) async {
    await _runMutation(() => _repository.saveSettings(settings));
  }

  Future<AdminBackup> createBackup() async {
    late AdminBackup backup;
    await _runMutation(() async {
      backup = await _repository.createBackup();
    });
    return backup;
  }

  Future<int> seedDatabase() async {
    var inserted = 0;
    await _runMutation(() async {
      inserted = await _repository.seedDatabase();
    });
    return inserted;
  }

  Future<int> resetDemoScores() async {
    var deleted = 0;
    await _runMutation(() async {
      deleted = await _repository.resetDemoScores();
    });
    return deleted;
  }

  Future<T> _runMutation<T>(Future<T> Function() action) async {
    _errorMessage = null;
    _isMutating = true;
    try {
      final result = await action();
      await _loadAll();
      return result;
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      rethrow;
    } finally {
      _isMutating = false;
    }
  }

  Future<void> _loadAll() async {
    try {
      final values = await Future.wait<Object>([
        _repository.loadUsers(),
        _repository.loadParentStudentLinks(),
        _repository.loadScores(),
        _repository.loadAnalytics(),
        _repository.loadDatabaseStatus(),
        _repository.loadSettings(),
      ]);
      _users = values[0] as List<AdminUser>;
      _links = values[1] as List<ParentStudentLink>;
      _scores = values[2] as List<AdminScore>;
      _analytics = values[3] as AdminAnalytics;
      _database = values[4] as AdminDatabaseStatus;
      _settings = values[5] as AdminPlatformSettings;
      _errorMessage = null;
    } catch (error) {
      _errorMessage = _readableError(error);
      rethrow;
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
      if (!_isDisposed && _sharedStoreChangedDuringLoad && !_isMutating) {
        _sharedStoreChangedDuringLoad = false;
        _scheduleSharedStoreRefresh();
      }
    }
  }

  String _readableError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    return message.isEmpty
        ? 'Admin data could not be loaded. Try refreshing.'
        : message;
  }
}
