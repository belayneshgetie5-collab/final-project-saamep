import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/files/material_file_types.dart';

void main() {
  test('maps supported material file extensions to their MIME types', () {
    expect(materialFileMimeType('textbook.pdf'), 'application/pdf');
    expect(materialFileMimeType('letter.doc'), 'application/msword');
    expect(
      materialFileMimeType('recommendation.docx'),
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    );
    expect(materialFileMimeType('slides.pptx'), isNull);
  });
}
