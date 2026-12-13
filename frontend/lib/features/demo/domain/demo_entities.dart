import '../../auth/domain/entities/auth_user_entity.dart';

class DemoMaterial {
  const DemoMaterial({
    required this.subject,
    required this.chapter,
    required this.title,
    required this.kind,
    required this.content,
    this.id = '',
    this.grade = 'Grade 8',
    this.examYear,
    this.fileName,
    this.fileDataBase64,
    this.fileStorageKey,
    this.sourceType = 'upload',
    this.description,
    this.durationSeconds,
    this.thumbnailUrl,
    this.contentJson,
    this.authorOrSource,
    this.materialType,
    this.fileFormat,
    this.fileSizeLabel,
    this.isPublished = true,
    this.titleAm,
    this.descriptionAm,
    this.chapterAm,
    this.contentAm,
  });

  final String id;
  final String subject;
  final String grade;
  final String? examYear;
  final String chapter;
  final String title;
  final String kind;
  final String content;
  final String? fileName;
  final String? fileDataBase64;
  final String? fileStorageKey;
  final String sourceType;
  final String? description;
  final int? durationSeconds;
  final String? thumbnailUrl;
  final Map<String, Object?>? contentJson;
  final String? authorOrSource;
  final String? materialType;
  final String? fileFormat;
  final String? fileSizeLabel;
  final bool isPublished;
  final String? titleAm;
  final String? descriptionAm;
  final String? chapterAm;
  final String? contentAm;

  bool get hasFile => fileDataBase64 != null || fileStorageKey != null;
}

class DemoMaterialProgress {
  const DemoMaterialProgress({
    required this.username,
    required this.materialId,
    required this.lastChapterIndex,
    required this.progressPercent,
    required this.isCompleted,
    required this.lastReadAt,
  });

  final String username;
  final String materialId;
  final int lastChapterIndex;
  final double progressPercent;
  final bool isCompleted;
  final DateTime lastReadAt;
}

class DemoQuestion {
  const DemoQuestion({
    required this.subject,
    required this.chapter,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.id = '',
    this.grade = 'Grade 8',
    this.assessmentType = 'Quiz',
    this.quizId,
    this.quizTitle,
    this.chapterAm,
    this.promptAm,
    this.optionsAm,
    this.explanationAm,
  });

  final String id;
  final String subject;
  final String grade;
  final String chapter;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String assessmentType;
  final String? quizId;
  final String? quizTitle;
  final String? chapterAm;
  final String? promptAm;
  final List<String>? optionsAm;
  final String? explanationAm;
}

class DemoQuiz {
  const DemoQuiz({
    required this.id,
    required this.subject,
    required this.grade,
    required this.title,
    required this.chapter,
    required this.durationMinutes,
    required this.isPublished,
    required this.createdAt,
    required this.createdBy,
    this.examType = 'CHAPTER_QUIZ',
    this.examYear,
    this.difficulty = 'Standard',
    this.examMode = 'practice',
    this.isComprehensive = false,
    this.titleAm,
    this.chapterAm,
  });

  final String id;
  final String subject;
  final String grade;
  final String title;
  final String chapter;
  final int durationMinutes;
  final bool isPublished;
  final DateTime createdAt;
  final String createdBy;
  final String examType;
  final String? examYear;
  final String difficulty;
  final String examMode;
  final bool isComprehensive;
  final String? titleAm;
  final String? chapterAm;
}

class DemoQuizResult {
  const DemoQuizResult({
    required this.username,
    required this.subject,
    required this.score,
    required this.total,
    required this.completedAt,
    this.weakChapters = const [],
    this.answers = const [],
    this.assessmentType = 'Quiz',
    this.quizId,
    this.quizTitle,
  });

  final String username;
  final String subject;
  final int score;
  final int total;
  final DateTime completedAt;
  final List<String> weakChapters;
  final List<int> answers;
  final String assessmentType;
  final String? quizId;
  final String? quizTitle;

  int get percentage => total == 0 ? 0 : (score * 100 ~/ total);
}

class DemoParentLink {
  const DemoParentLink({
    required this.id,
    required this.parentUsername,
    required this.studentUsername,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String parentUsername;
  final String studentUsername;
  final AccountStatus status;
  final DateTime createdAt;
}

class DemoStudyPlan {
  const DemoStudyPlan({
    required this.id,
    required this.username,
    required this.subject,
    required this.durationDays,
    required this.weakChapters,
    required this.createdAt,
    this.title,
    this.titleAm,
    this.guidance = '',
    this.guidanceAm,
    this.resourceIds = const [],
    this.grade = 'Grade 8',
    this.weakTopic,
    this.weakTopicAm,
    this.dailyFocus = const [],
    this.dailyFocusAm = const [],
    this.weakChaptersAm = const [],
    this.videoIds = const [],
    this.quizIds = const [],
    this.completedDays = const [],
    this.assignedByTeacher = true,
    this.triggerScore,
    this.triggerAssessment,
    this.triggerAssessmentAm,
  });

  final String id;
  final String username;
  final String subject;
  final int durationDays;
  final List<String> weakChapters;
  final DateTime createdAt;
  final String? title;
  final String? titleAm;
  final String guidance;
  final String? guidanceAm;
  final List<String> resourceIds;
  final String grade;
  final String? weakTopic;
  final String? weakTopicAm;
  final List<String> dailyFocus;
  final List<String> dailyFocusAm;
  final List<String> weakChaptersAm;
  final List<String> videoIds;
  final List<String> quizIds;
  final List<int> completedDays;
  final bool assignedByTeacher;
  final int? triggerScore;
  final String? triggerAssessment;
  final String? triggerAssessmentAm;

  List<String> get dailyTasks => List.generate(durationDays, (index) {
        final chapter = weakChapters.isEmpty
            ? subject
            : weakChapters[index % weakChapters.length];
        final objective = switch ((durationDays, index)) {
          (3, 0) => 'Concept & Textbook Study',
          (3, 1) => 'Video Lesson & Guided Notes',
          (3, _) => 'Mistake Remediation & Mastery Retake Checkpoint',
          (7, 0) => 'Concept & Textbook Study • Concept Map',
          (7, 1) => 'Concept & Textbook Study • Textbook Practice',
          (7, 2) => 'Video Lesson & Guided Notes • Video Lesson',
          (7, 3) => 'Video Lesson & Guided Notes • Guided Notes',
          (7, 4) => 'Mistake Remediation • Mistake Review',
          (7, 5) => 'Mistake Remediation • Targeted Remediation',
          _ => 'Mastery Retake Checkpoint',
        };
        final detail =
            index < dailyFocus.length ? dailyFocus[index].trim() : '';
        return [
          '$objective • $chapter',
          if (detail.isNotEmpty && detail != objective) detail,
        ].join(' — ');
      });

  List<String> get dailyTasksAm => List.generate(durationDays, (index) {
        final chapter = weakChaptersAm.isNotEmpty
            ? weakChaptersAm[index % weakChaptersAm.length]
            : weakChapters.isEmpty
                ? subject
                : weakChapters[index % weakChapters.length];
        final objective = switch ((durationDays, index)) {
          (3, 0) => 'ጽንሰ ሀሳብና የመማሪያ መጽሐፍ ጥናት',
          (3, 1) => 'የቪዲዮ ትምህርትና የተመራ ማስታወሻ',
          (3, _) => 'የስህተት ማስተካከያና የብቃት ዳግም ፈተና',
          (7, 0) => 'ጽንሰ ሀሳብና የመማሪያ መጽሐፍ ጥናት • የጽንሰ ሀሳብ ካርታ',
          (7, 1) => 'ጽንሰ ሀሳብና የመማሪያ መጽሐፍ ጥናት • የመጽሐፍ ልምምድ',
          (7, 2) => 'የቪዲዮ ትምህርትና የተመራ ማስታወሻ • የቪዲዮ ትምህርት',
          (7, 3) => 'የቪዲዮ ትምህርትና የተመራ ማስታወሻ • የተመራ ማስታወሻ',
          (7, 4) => 'የስህተት ማስተካከያ • የስህተት ክለሳ',
          (7, 5) => 'የስህተት ማስተካከያ • የታለመ ማሻሻያ',
          _ => 'የብቃት ዳግም ፈተና',
        };
        final detail =
            index < dailyFocusAm.length ? dailyFocusAm[index].trim() : '';
        return [
          '$objective • $chapter',
          if (detail.isNotEmpty) detail,
        ].join(' — ');
      });

  int get completedDayCount => completedDays.toSet().length;
}

class DemoAccount {
  const DemoAccount({
    required this.user,
    required this.passwordHash,
    this.linkedStudentUsername,
    this.gradeSection,
    this.gradeVerified = false,
    this.gender,
  });

  final AuthUserEntity user;
  final String passwordHash;
  final String? linkedStudentUsername;
  final String? gradeSection;
  final bool gradeVerified;
  final String? gender;
}

class DemoRegistrationDetails {
  const DemoRegistrationDetails({
    required this.email,
    this.proofReference,
    this.parentId,
    this.linkedStudentUsername,
  });

  final String email;
  final String? proofReference;
  final String? parentId;
  final String? linkedStudentUsername;
}
