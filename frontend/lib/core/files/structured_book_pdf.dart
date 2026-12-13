import '../../features/learning/domain/learning_entities.dart';

List<int> createStructuredBookPdf(LearningMaterial material) {
  final lines = <String>[material.title, ''];
  final chapters = learningBookChapters(material);
  for (final chapter in chapters) {
    lines
      ..add(chapter.title)
      ..add('');
    for (final section in chapter.sections) {
      if (section.heading.isNotEmpty) lines.add(section.heading);
      if (section.body.isNotEmpty) lines.addAll(_wrap(section.body));
      for (final example in section.examples) {
        lines.addAll(_wrap('Example: $example'));
      }
      for (final point in section.keyPoints) {
        lines.addAll(_wrap('Key takeaway: $point'));
      }
      lines.add('');
    }
  }
  if (chapters.isEmpty && (material.content?.isNotEmpty ?? false)) {
    lines.addAll(_wrap(material.content!));
  }
  final asciiLines = lines.map(_asciiText).toList(growable: false);
  final pages = <List<String>>[
    for (var start = 0; start < asciiLines.length; start += 50)
      asciiLines.skip(start).take(50).toList(growable: false),
  ];
  if (pages.isEmpty) pages.add([_asciiText(material.title)]);

  final pageRefs = [
    for (var index = 0; index < pages.length; index++) '${3 + index * 2} 0 R',
  ];
  final fontObjectId = 3 + pages.length * 2;
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${pageRefs.join(' ')}] /Count ${pages.length} >>',
  ];
  for (var index = 0; index < pages.length; index++) {
    final pageObjectId = 3 + index * 2;
    final streamObjectId = pageObjectId + 1;
    final stream = StringBuffer('BT /F1 11 Tf 50 790 Td 14 TL\n');
    for (final line in pages[index]) {
      stream.write('(${_pdfEscape(line)}) Tj T*\n');
    }
    stream.write('ET');
    final streamText = stream.toString();
    objects
      ..add(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 842] '
        '/Resources << /Font << /F1 $fontObjectId 0 R >> >> '
        '/Contents $streamObjectId 0 R >>',
      )
      ..add(
        '<< /Length ${streamText.length} >>\nstream\n$streamText\nendstream',
      );
  }
  objects.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');

  final output = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (var index = 0; index < objects.length; index++) {
    offsets.add(output.length);
    output
      ..write('${index + 1} 0 obj\n')
      ..write(objects[index])
      ..write('\nendobj\n');
  }
  final xrefOffset = output.length;
  output
    ..write('xref\n0 ${objects.length + 1}\n')
    ..write('0000000000 65535 f \n');
  for (final offset in offsets.skip(1)) {
    output.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  output
    ..write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n')
    ..write('startxref\n$xrefOffset\n%%EOF\n');
  return output.toString().codeUnits;
}

List<String> _wrap(String value, {int limit = 88}) {
  final words = _asciiText(value).split(RegExp(r'\s+'));
  final lines = <String>[];
  var current = '';
  for (final word in words) {
    if (word.isEmpty) continue;
    if (current.isNotEmpty && current.length + word.length + 1 > limit) {
      lines.add(current);
      current = '';
    }
    current = current.isEmpty ? word : '$current $word';
  }
  if (current.isNotEmpty) lines.add(current);
  return lines;
}

String _asciiText(String value) => String.fromCharCodes(
      value.runes.map((rune) => rune >= 32 && rune <= 126 ? rune : 32),
    );

String _pdfEscape(String value) =>
    value.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');
