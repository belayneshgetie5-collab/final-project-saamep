import 'dart:convert';
import 'dart:html' as html;

void downloadCsv(String filename, String contents) {
  final blob = html.Blob(
    [utf8.encode('\uFEFF$contents')],
    'text/csv;charset=utf-8',
  );
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
