Future<void> writeLocalBinaryFile(String key, List<int> bytes) =>
    Future.error(UnsupportedError('Local binary files are not supported.'));

Future<List<int>?> readLocalBinaryFile(String key) =>
    Future.error(UnsupportedError('Local binary files are not supported.'));

Future<void> deleteLocalBinaryFile(String key) =>
    Future.error(UnsupportedError('Local binary files are not supported.'));

Future<void> clearLocalBinaryFiles() =>
    Future.error(UnsupportedError('Local binary files are not supported.'));
