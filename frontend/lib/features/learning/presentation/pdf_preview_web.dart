import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

Future<bool> openPdfBytes(List<int> bytes) async {
  if (bytes.isEmpty) return false;
  final blob = html.Blob([Uint8List.fromList(bytes)], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
  Timer(const Duration(minutes: 2), () => html.Url.revokeObjectUrl(url));
  return true;
}
