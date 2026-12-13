import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import '../../../core/files/material_file_types.dart';

Future<bool> openMaterialFileBytes({
  required String fileName,
  required List<int> bytes,
}) async {
  if (bytes.isEmpty) return false;

  final extension = fileName.split('.').last.toLowerCase();
  final contentType = materialFileMimeType(fileName);
  if (contentType == null) return false;

  final blob = html.Blob([Uint8List.fromList(bytes)], contentType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  if (extension == 'pdf') {
    html.window.open(url, '_blank');
  } else {
    final anchor = html.AnchorElement(href: url)
      ..download = fileName
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
  }
  Timer(const Duration(minutes: 2), () => html.Url.revokeObjectUrl(url));
  return true;
}
