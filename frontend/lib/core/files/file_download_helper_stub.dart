Future<String?> saveDownloadedBytes({
  required String fileName,
  required List<int> bytes,
  required String contentType,
}) =>
    throw UnsupportedError(
        'File downloads are not supported on this platform.');

Future<String?> downloadFileUrl({
  required String url,
  required String fileName,
}) =>
    throw UnsupportedError(
        'File downloads are not supported on this platform.');
