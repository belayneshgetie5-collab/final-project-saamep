import 'dart:typed_data';

class PickedMaterialFile {
  const PickedMaterialFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}
