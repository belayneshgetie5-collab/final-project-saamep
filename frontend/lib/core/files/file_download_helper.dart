import 'file_download_helper_stub.dart'
    if (dart.library.io) 'file_download_helper_io.dart'
    if (dart.library.html) 'file_download_helper_web.dart' as implementation;

Future<String?> saveDownloadedBytes({
  required String fileName,
  required List<int> bytes,
  required String contentType,
}) =>
    implementation.saveDownloadedBytes(
      fileName: fileName,
      bytes: bytes,
      contentType: contentType,
    );

Future<String?> downloadFileUrl({
  required String url,
  required String fileName,
}) =>
    implementation.downloadFileUrl(url: url, fileName: fileName);
