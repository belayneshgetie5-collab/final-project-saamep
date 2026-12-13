import 'external_launcher_stub.dart'
    if (dart.library.html) 'external_launcher_web.dart' as implementation;

Future<bool> openExternalUrl(String url) => implementation.openExternalUrl(url);
