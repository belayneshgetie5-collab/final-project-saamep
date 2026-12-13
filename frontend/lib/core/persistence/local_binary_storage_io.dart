import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

Future<void> writeLocalBinaryFile(String key, List<int> bytes) async {
  final file = await _fileFor(key);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

Future<List<int>?> readLocalBinaryFile(String key) async {
  final file = await _fileFor(key);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<void> deleteLocalBinaryFile(String key) async {
  final file = await _fileFor(key);
  if (await file.exists()) await file.delete();
}

Future<void> clearLocalBinaryFiles() async {
  final directory = await getApplicationDocumentsDirectory();
  final cacheDirectory = Directory(path.join(directory.path, 'saamep', 'binary'));
  if (await cacheDirectory.exists()) {
    await cacheDirectory.delete(recursive: true);
  }
}

Future<File> _fileFor(String key) async {
  final directory = await getApplicationDocumentsDirectory();
  return File(
    path.join(directory.path, 'saamep', 'binary', '${_keyHash(key)}.bin'),
  );
}

String _keyHash(String key) {
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(key)) {
    hash = ((hash ^ byte) * 0x100000001b3) & 0xffffffffffffffff;
  }
  return hash.toRadixString(16);
}
