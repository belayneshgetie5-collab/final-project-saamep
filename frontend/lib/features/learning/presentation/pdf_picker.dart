import 'material_file_picker.dart';
import 'picked_pdf.dart';

Future<PickedPdf?> pickPdfFile() async {
  final file = await pickMaterialFile();
  if (file == null) return null;
  if (!file.name.toLowerCase().endsWith('.pdf')) {
    throw const FormatException('Unsupported Format');
  }
  return PickedPdf(name: file.name, bytes: file.bytes);
}
