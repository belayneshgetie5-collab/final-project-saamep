import 'material_file_opener_stub.dart'
    if (dart.library.html) 'material_file_opener_web.dart' as implementation;

Future<bool> openMaterialFileBytes({
  required String fileName,
  required List<int> bytes,
}) =>
    implementation.openMaterialFileBytes(fileName: fileName, bytes: bytes);
