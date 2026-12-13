import 'local_binary_storage_stub.dart'
    if (dart.library.io) 'local_binary_storage_io.dart'
    if (dart.library.html) 'local_binary_storage_web.dart' as implementation;

Future<void> writeLocalBinaryFile(String key, List<int> bytes) =>
    implementation.writeLocalBinaryFile(key, bytes);

Future<List<int>?> readLocalBinaryFile(String key) =>
    implementation.readLocalBinaryFile(key);

Future<void> deleteLocalBinaryFile(String key) =>
    implementation.deleteLocalBinaryFile(key);

Future<void> clearLocalBinaryFiles() =>
    implementation.clearLocalBinaryFiles();
