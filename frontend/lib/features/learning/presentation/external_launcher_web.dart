import 'dart:html' as html;

Future<bool> openExternalUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return false;
  html.window.open(uri.toString(), '_blank');
  return true;
}
