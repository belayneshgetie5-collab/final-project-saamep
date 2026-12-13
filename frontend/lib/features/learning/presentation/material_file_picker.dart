import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../core/files/material_file_types.dart';
import 'picked_material_file.dart';

export 'picked_material_file.dart';

Future<PickedMaterialFile?> pickMaterialFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: materialFileMimeTypes.keys.toList(growable: false),
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final file = result.files.single;
  if (materialFileMimeType(file.name) == null) {
    throw const FormatException('Unsupported Format');
  }

  Uint8List? bytes = file.bytes;
  if (bytes == null && file.readStream != null) {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in file.readStream!) {
      builder.add(chunk);
    }
    bytes = builder.takeBytes();
  }
  if (bytes == null && !kIsWeb && file.path != null) {
    bytes = await XFile(file.path!).readAsBytes();
  }
  if (bytes == null) {
    throw StateError('The file picker returned no file data.');
  }
  if (bytes.isEmpty) {
    throw const FormatException('The selected file is empty.');
  }

  return PickedMaterialFile(name: file.name, bytes: bytes);
}
