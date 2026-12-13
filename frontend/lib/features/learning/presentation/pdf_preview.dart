import 'pdf_preview_stub.dart' if (dart.library.html) 'pdf_preview_web.dart'
    as implementation;

Future<bool> openPdfBytes(List<int> bytes) =>
    implementation.openPdfBytes(bytes);
