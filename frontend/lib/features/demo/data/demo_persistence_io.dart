import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

Directory? _storageDirectory;

Future<void> initializeDemoPersistence({String? directoryPath}) async {
  final baseDirectory = directoryPath == null
      ? await getApplicationDocumentsDirectory()
      : Directory(directoryPath);
  _storageDirectory = Directory(
    directoryPath == null
        ? path.join(baseDirectory.path, 'saamep')
        : baseDirectory.path,
  );
  await _storageDirectory!.create(recursive: true);
}

String? readDemoSnapshot(String key) {
  final file = _snapshotFile(key);
  return file.existsSync() ? file.readAsStringSync() : null;
}

void writeDemoSnapshot(String key, String value) {
  _snapshotFile(key).writeAsStringSync(value, flush: true);
}

void deleteDemoSnapshot(String key) {
  final file = _snapshotFile(key);
  if (file.existsSync()) file.deleteSync();
}

File _snapshotFile(String key) {
  _validateKey(key);
  final directory = _storageDirectory;
  if (directory == null) {
    throw StateError('Demo persistence has not been initialized.');
  }
  return File(path.join(directory.path, '$key.json'));
}

void _validateKey(String key) {
  if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(key)) {
    throw ArgumentError.value(key, 'key', 'Snapshot key is invalid.');
  }
}
