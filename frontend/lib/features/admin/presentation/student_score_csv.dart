import '../domain/admin_entities.dart';
import '../../auth/domain/entities/auth_user_entity.dart';

List<AdminScoreDraft> parseStudentScoreCsv(
  String contents,
  List<AdminUser> users,
) {
  final rows = _parseCsv(contents);
  if (rows.isEmpty) throw const FormatException('The CSV file is empty.');

  final headers = rows.first
      .map((value) => value.replaceFirst('\uFEFF', '').trim().toLowerCase())
      .toList();
  const requiredHeaders = [
    'username',
    'subject',
    'assessment',
    'score',
    'maximumscore',
  ];
  final columnIndexes = <String, int>{};
  for (final header in requiredHeaders) {
    final index = headers.indexOf(header);
    if (index < 0) {
      throw FormatException('CSV is missing the "$header" column.');
    }
    columnIndexes[header] = index;
  }

  final students = {
    for (final user in users)
      if (user.role == UserRole.student && user.isActive)
        user.username.toLowerCase(): user,
  };
  final drafts = <AdminScoreDraft>[];
  for (var index = 1; index < rows.length; index++) {
    final row = rows[index];
    if (row.every((value) => value.trim().isEmpty)) continue;
    final line = index + 1;
    if (row.length < headers.length) {
      throw FormatException('CSV row $line has fewer values than its header.');
    }
    String value(String header) => row[columnIndexes[header]!].trim();

    final student = students[value('username').toLowerCase()];
    if (student == null) {
      throw FormatException(
        'CSV row $line references an unknown or inactive student username.',
      );
    }
    final subject = value('subject');
    final assessment = value('assessment');
    final score = double.tryParse(value('score'));
    final maximumScore = double.tryParse(value('maximumscore'));
    if (subject.isEmpty ||
        assessment.isEmpty ||
        score == null ||
        maximumScore == null ||
        maximumScore <= 0 ||
        score < 0 ||
        score > maximumScore) {
      throw FormatException(
        'CSV row $line needs a subject, assessment, and valid score/maximum score.',
      );
    }
    drafts.add(
      AdminScoreDraft(
        studentUserId: student.id,
        subject: subject,
        assessment: assessment,
        score: score,
        maximumScore: maximumScore,
      ),
    );
    if (drafts.length > 500) {
      throw const FormatException(
          'A CSV upload can contain at most 500 scores.');
    }
  }
  if (drafts.isEmpty) {
    throw const FormatException('The CSV contains no score rows to import.');
  }
  return drafts;
}

List<List<String>> _parseCsv(String source) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var index = 0; index < source.length; index++) {
    final character = source[index];
    if (quoted) {
      if (character == '"') {
        if (index + 1 < source.length && source[index + 1] == '"') {
          field.write('"');
          index++;
        } else {
          quoted = false;
        }
      } else {
        field.write(character);
      }
      continue;
    }
    if (character == '"' && field.isEmpty) {
      quoted = true;
    } else if (character == ',') {
      row.add(field.toString());
      field.clear();
    } else if (character == '\n' || character == '\r') {
      row.add(field.toString());
      field.clear();
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
      row = <String>[];
      if (character == '\r' &&
          index + 1 < source.length &&
          source[index + 1] == '\n') {
        index++;
      }
    } else if (character == '"') {
      throw const FormatException('The CSV contains an unexpected quote.');
    } else {
      field.write(character);
    }
  }
  if (quoted) {
    throw const FormatException('The CSV has an unclosed quoted field.');
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    row.add(field.toString());
    if (row.any((value) => value.isNotEmpty)) rows.add(row);
  }
  return rows;
}
