import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/auth/domain/failures/auth_failures.dart';
import '../../features/auth/domain/usecases/sync_queued_registrations_usecase.dart';

class OfflineRegistrationSyncService {
  OfflineRegistrationSyncService({
    required Connectivity connectivity,
    required SyncQueuedRegistrationsUseCase syncQueuedRegistrationsUseCase,
    required void Function(int count) onSynchronized,
    required void Function(Object error, StackTrace stackTrace) onError,
    Future<void> Function()? syncLearningWrites,
  })  : _connectivity = connectivity,
        _syncQueuedRegistrationsUseCase = syncQueuedRegistrationsUseCase,
        _onSynchronized = onSynchronized,
        _onError = onError,
        _syncLearningWrites = syncLearningWrites;

  final Connectivity _connectivity;
  final SyncQueuedRegistrationsUseCase _syncQueuedRegistrationsUseCase;
  final void Function(int count) _onSynchronized;
  final void Function(Object error, StackTrace stackTrace) _onError;
  final Future<void> Function()? _syncLearningWrites;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isSyncing = false;

  Future<void> start() async {
    await _syncIfOnline(await _connectivity.checkConnectivity());
    _subscription ??= _connectivity.onConnectivityChanged.listen(
      (results) => unawaited(_syncIfOnline(results)),
      onError: (Object error, StackTrace stackTrace) =>
          _onError(error, stackTrace),
    );
  }

  Future<void> _syncIfOnline(List<ConnectivityResult> results) async {
    if (_isSyncing ||
        results.every((result) => result == ConnectivityResult.none)) {
      return;
    }
    _isSyncing = true;
    try {
      final count = await _syncQueuedRegistrationsUseCase();
      if (count > 0) _onSynchronized(count);
      try {
        await _syncLearningWrites?.call();
      } catch (error, stackTrace) {
        _onError(error, stackTrace);
      }
    } on AuthFailure catch (error, stackTrace) {
      _onError(error, stackTrace);
    } on DatabaseException catch (error, stackTrace) {
      _onError(error, stackTrace);
    } on PlatformException catch (error, stackTrace) {
      _onError(error, stackTrace);
    } on FormatException catch (error, stackTrace) {
      _onError(error, stackTrace);
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
  }
}
