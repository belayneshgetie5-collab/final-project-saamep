import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

Future<String?> saveDownloadedBytes({
  required String fileName,
  required List<int> bytes,
  required String contentType,
}) async {
  if (bytes.isEmpty)
    throw ArgumentError.value(bytes, 'bytes', 'Cannot be empty.');
  final directory =
      await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  await directory.create(recursive: true);
  final file = File(path.join(directory.path, _safeFileName(fileName)));
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<String?> downloadFileUrl({
  required String url,
  required String fileName,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !const ['http', 'https'].contains(uri.scheme)) {
    throw ArgumentError.value(url, 'url', 'Expected an HTTP(S) download URL.');
  }
  final response = await http.get(uri);
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw HttpException(
      'Download failed with HTTP ${response.statusCode}.',
      uri: uri,
    );
  }
  return saveDownloadedBytes(
    fileName: fileName,
    bytes: response.bodyBytes,
    contentType: response.headers['content-type'] ?? 'application/octet-stream',
  );
}

String _safeFileName(String fileName) {
  final cleaned =
      path.basename(fileName).replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  return cleaned.isEmpty ? 'learning-material.pdf' : cleaned;
}
