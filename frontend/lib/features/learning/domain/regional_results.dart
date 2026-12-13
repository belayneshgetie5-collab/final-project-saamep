import '../../../core/learning/grade8_subjects.dart';

const saamepRegionalExamYears = [
  '2015 E.C.',
  '2016 E.C.',
  '2017 E.C.',
  '2018 E.C.',
  '2019 E.C.',
];

class PendingRegionalResult {
  const PendingRegionalResult({
    required this.subject,
    required this.examYear,
    required this.submittedAt,
  });

  final String subject;
  final String examYear;
  final DateTime? submittedAt;
}

class PublishedRegionalResult {
  const PublishedRegionalResult({
    required this.subject,
    required this.examYear,
    this.grade = 8,
    required this.score,
    required this.totalQuestions,
    required this.percentage,
    required this.status,
    this.publishedAt,
  });

  final String subject;
  final String examYear;
  final int grade;
  final double score;
  final double totalQuestions;
  final double percentage;
  final String status;
  final DateTime? publishedAt;
}

class StudentRegionalResults {
  const StudentRegionalResults({
    this.fullName = '',
    this.username = '',
    this.rollNo = '',
    this.school = '',
    this.grade = 8,
    this.section = '',
    this.published = const [],
    this.pending = const [],
  });

  final String fullName;
  final String username;
  final String rollNo;
  final String school;
  final int grade;
  final String section;
  final List<PublishedRegionalResult> published;
  final List<PendingRegionalResult> pending;

  List<PublishedRegionalResult> forYear(String year) =>
      published.where((item) => item.examYear == year).toList(growable: false);

  double? averageForYear(String year) {
    final rows = forYear(year);
    if (rows.isEmpty) return null;
    return rows.fold<double>(0, (sum, item) => sum + item.percentage) /
        rows.length;
  }
}

class AdminRegionalResult {
  const AdminRegionalResult({
    required this.id,
    required this.studentName,
    required this.studentUsername,
    required this.rollNo,
    required this.school,
    required this.section,
    required this.subject,
    required this.examYear,
    this.grade = 8,
    required this.score,
    required this.totalQuestions,
    required this.status,
    this.submittedAt,
    this.publishedAt,
  });

  final String id;
  final String studentName;
  final String studentUsername;
  final String rollNo;
  final String school;
  final String section;
  final String subject;
  final String examYear;
  final int grade;
  final double score;
  final double totalQuestions;
  final String status;
  final DateTime? submittedAt;
  final DateTime? publishedAt;

  double get percentage =>
      totalQuestions == 0 ? 0 : score / totalQuestions * 100;
}

abstract interface class StudentRegionalResultsRepository {
  Future<StudentRegionalResults> loadStudentRegionalResults();
  Future<StudentRegionalResults> loadParentRegionalResults(String studentId);
  Future<void> submitRegionalExam(
    String examId,
    String sessionToken,
    List<Map<String, Object?>> answers,
  );
}

abstract interface class AdminRegionalResultsRepository {
  Future<List<AdminRegionalResult>> loadAdminRegionalResults({
    String? examYear,
    String? subject,
    String? section,
    String? status,
  });

  Future<void> publishAdminRegionalResults({
    List<String> ids = const [],
    String? examYear,
    String? subject,
    String? section,
  });

  Future<void> uploadAdminRegionalResults(
    List<Map<String, Object?>> rows,
  );
}

bool isCanonicalRegionalSubject(String value) =>
    saamepGrade8Subjects.contains(canonicalSaamepSubject(value));
