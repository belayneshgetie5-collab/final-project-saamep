import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

Future<String?> saveDownloadedBytes({
  required String fileName,
  required List<int> bytes,
  required String contentType,
}) async {
  if (bytes.isEmpty)
    throw ArgumentError.value(bytes, 'bytes', 'Cannot be empty.');
  final blob = html.Blob([Uint8List.fromList(bytes)], contentType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  _clickDownload(url, fileName);
  Timer(const Duration(minutes: 2), () => html.Url.revokeObjectUrl(url));
  return 'browser-download';
}

Future<String?> downloadFileUrl({
  required String url,
  required String fileName,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !const ['http', 'https'].contains(uri.scheme)) {
    throw ArgumentError.value(url, 'url', 'Expected an HTTP(S) download URL.');
  }
  _clickDownload(url, fileName);
  return 'browser-download';
}

void _clickDownload(String url, String fileName) {
  final anchor = html.AnchorElement(href: url)
    ..download = fileName
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
}
