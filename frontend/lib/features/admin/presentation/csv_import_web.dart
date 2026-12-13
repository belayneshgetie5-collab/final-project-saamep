import 'dart:html' as html;

import 'csv_import_file.dart';

Future<CsvImportFile?> pickCsvFile() async {
  final input = html.FileUploadInputElement()
    ..accept = '.csv,text/csv'
    ..multiple = false;
  input.click();
  await input.onChange.first;
  final files = input.files;
  final file = files == null || files.isEmpty ? null : files.first;
  if (file == null) return null;

  final reader = html.FileReader()..readAsText(file);
  await reader.onLoad.first;
  final result = reader.result;
  if (result is! String) {
    throw const FormatException(
        'The selected CSV file could not be read as text.');
  }
  return CsvImportFile(name: file.name, contents: result);
}
