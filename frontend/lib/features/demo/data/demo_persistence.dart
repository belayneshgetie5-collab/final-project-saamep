import '../../../core/persistence/local_binary_storage.dart';

import 'demo_persistence_stub.dart'
    if (dart.library.io) 'demo_persistence_io.dart'
    if (dart.library.html) 'demo_persistence_web.dart' as implementation;

String? readDemoSnapshot(String key) => implementation.readDemoSnapshot(key);

void writeDemoSnapshot(String key, String value) =>
    implementation.writeDemoSnapshot(key, value);

void deleteDemoSnapshot(String key) => implementation.deleteDemoSnapshot(key);

Future<void> writeDemoBookFile(String key, List<int> bytes) =>
    writeLocalBinaryFile('demo:$key', bytes);

Future<List<int>?> readDemoBookFile(String key) =>
    readLocalBinaryFile('demo:$key');

Future<void> deleteDemoBookFile(String key) =>
    deleteLocalBinaryFile('demo:$key');

Future<void> initializeDemoPersistence({String? directoryPath}) =>
    implementation.initializeDemoPersistence(directoryPath: directoryPath);
