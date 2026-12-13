import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _databaseName = 'saamep_local_binary_files';
const _storeName = 'files';
Future<web.IDBDatabase>? _database;

Future<void> writeLocalBinaryFile(String key, List<int> bytes) async {
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName.toJS, 'readwrite');
  transaction.objectStore(_storeName).put(
        Uint8List.fromList(bytes).toJS,
        key.toJS,
      );
  await _waitForTransaction(transaction);
}

Future<List<int>?> readLocalBinaryFile(String key) async {
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName.toJS, 'readonly');
  final request = transaction.objectStore(_storeName).get(key.toJS);
  await _waitForRequest(request);
  final value = request.result;
  if (value == null) return null;
  return Uint8List.fromList((value as JSUint8Array).toDart);
}

Future<void> deleteLocalBinaryFile(String key) async {
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName.toJS, 'readwrite');
  transaction.objectStore(_storeName).delete(key.toJS);
  await _waitForTransaction(transaction);
}

Future<void> clearLocalBinaryFiles() async {
  final database = await _openDatabase();
  final transaction = database.transaction(_storeName.toJS, 'readwrite');
  transaction.objectStore(_storeName).clear();
  await _waitForTransaction(transaction);
}

Future<web.IDBDatabase> _openDatabase() => _database ??= _createDatabase();

Future<web.IDBDatabase> _createDatabase() async {
  final factory = web.window.indexedDB;
  final request = factory.open(_databaseName, 1);
  request.addEventListener(
    'upgradeneeded',
    ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_storeName);
    }).toJS,
  );
  await _waitForRequest(request);
  return request.result as web.IDBDatabase;
}

Future<void> _waitForRequest(web.IDBRequest request) {
  final completer = Completer<void>();
  request.addEventListener(
    'success',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS,
  );
  request.addEventListener(
    'error',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB request failed.'));
      }
    }).toJS,
  );
  return completer.future;
}

Future<void> _waitForTransaction(web.IDBTransaction transaction) {
  final completer = Completer<void>();
  transaction.addEventListener(
    'complete',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS,
  );
  transaction.addEventListener(
    'error',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB transaction failed.'));
      }
    }).toJS,
  );
  transaction.addEventListener(
    'abort',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('IndexedDB transaction was aborted.'),
        );
      }
    }).toJS,
  );
  return completer.future;
}
