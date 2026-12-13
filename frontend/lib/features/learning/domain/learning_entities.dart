class LearningMaterial {
  const LearningMaterial({
    required this.id,
    required this.title,
    required this.type,
    required this.subject,
    required this.grade,
    required this.chapter,
    this.examYear,
    required this.content,
    required this.filePath,
    this.fileUrl,
    this.fileName,
    this.fileSize,
    this.mimeType,
    this.bookCategory,
    this.sourceType,
    required this.videoUrl,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.materialId,
    this.chapterId,
    this.gradeLevel,
    this.authorOrSource,
    this.materialType,
    this.fileFormat,
    this.contentJson,
    this.fileSizeLabel,
    this.isPublished = true,
    this.progressPercent = 0,
    this.lastChapterIndex = 0,
    this.isCompleted = false,
    this.lastReadAt,
  });

  final String id;
  final String? materialId;
  final String title;
  final String type;
  final String subject;
  final String grade;
  final String chapter;
  final String? examYear;
  final String? content;
  final String? filePath;
  final String? fileUrl;
  final String? fileName;
  final int? fileSize;
  final String? mimeType;
  final String? bookCategory;
  final String? chapterId;
  final int? gradeLevel;
  final String? authorOrSource;
  final String? materialType;
  final String? fileFormat;
  final Map<String, Object?>? contentJson;
  final String? fileSizeLabel;
  final bool isPublished;
  final double progressPercent;
  final int lastChapterIndex;
  final bool isCompleted;
  final DateTime? lastReadAt;
  final String? sourceType;
  final String? videoUrl;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class LearningBookSection {
  const LearningBookSection({
    required this.heading,
    required this.body,
    this.keyPoints = const [],
    this.examples = const [],
  });

  final String heading;
  final String body;
  final List<String> keyPoints;
  final List<String> examples;
}

class LearningBookChapter {
  const LearningBookChapter({
    required this.title,
    required this.sections,
  });

  final String title;
  final List<LearningBookSection> sections;
}

List<LearningBookChapter> learningBookChapters(LearningMaterial material) {
  final rawChapters = material.contentJson?['chapters'];
  if (rawChapters is List) {
    final chapters = rawChapters.whereType<Map>().map((rawChapter) {
      final chapter = Map<String, Object?>.from(rawChapter);
      final rawSections = chapter['sections'];
      final sections = rawSections is List
          ? rawSections.whereType<Map>().map((rawSection) {
              final section = Map<String, Object?>.from(rawSection);
              return LearningBookSection(
                heading: section['heading'] is String
                    ? section['heading'] as String
                    : '',
                body:
                    section['body'] is String ? section['body'] as String : '',
                keyPoints: _bookStringList(
                    section['key_points'] ?? section['keyPoints']),
                examples: _bookStringList(section['examples']),
              );
            }).toList(growable: false)
          : const <LearningBookSection>[];
      return LearningBookChapter(
        title: chapter['title'] is String
            ? chapter['title'] as String
            : material.chapter,
        sections: sections,
      );
    }).toList(growable: false);
    if (chapters.isNotEmpty) return chapters;
  }
  if (material.content != null && material.content!.trim().isNotEmpty) {
    return [
      LearningBookChapter(
        title: material.chapter,
        sections: [
          LearningBookSection(
            heading: material.title,
            body: material.content!,
          ),
        ],
      ),
    ];
  }
  return const [];
}

List<String> _bookStringList(Object? value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const [];

class LearningVideo {
  const LearningVideo({
    required this.id,
    required this.subject,
    required this.grade,
    required this.chapter,
    required this.title,
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.createdAt,
    this.description,
    this.durationSeconds,
  });

  final String id;
  final String subject;
  final int grade;
  final String chapter;
  final String title;
  final String videoUrl;
  final String thumbnailUrl;
  final String? description;
  final int? durationSeconds;
  final DateTime createdAt;
}

class LearningVideoDraft {
  const LearningVideoDraft({
    required this.subject,
    required this.grade,
    required this.chapter,
    required this.title,
    required this.videoUrl,
    this.description,
    this.durationSeconds,
  });

  final String subject;
  final int grade;
  final String chapter;
  final String title;
  final String videoUrl;
  final String? description;
  final int? durationSeconds;
}

class LearningQuestion {
  const LearningQuestion({
    required this.id,
    required this.subject,
    required this.grade,
    required this.chapter,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.createdBy,
  });

  final String id;
  final String subject;
  final String grade;
  final String chapter;
  final String prompt;
  final List<String> options;
  final int? correctIndex;
  final String? explanation;
  final String createdBy;
}

class LearningQuizQuestion {
  const LearningQuizQuestion({
    required this.id,
    required this.quizId,
    required this.prompt,
    required this.options,
    this.correctIndex,
    this.explanation,
  });

  final String id;
  final String quizId;
  final String prompt;
  final List<String> options;
  final int? correctIndex;
  final String? explanation;
}

class LearningQuiz {
  const LearningQuiz({
    required this.id,
    required this.subject,
    required this.grade,
    required this.title,
    required this.chapter,
    required this.durationMinutes,
    required this.isPublished,
    required this.createdAt,
    this.examType = 'CHAPTER_QUIZ',
    this.examYear,
    this.difficulty = 'Standard',
    this.examMode = 'practice',
    this.isComprehensive = false,
    this.questionCount = 0,
    this.questions = const [],
  });

  final String id;
  final String subject;
  final int grade;
  final String title;
  final String chapter;
  final int durationMinutes;
  final bool isPublished;
  final DateTime createdAt;
  final String examType;
  final String? examYear;
  final String difficulty;
  final String examMode;
  final bool isComprehensive;
  final int questionCount;
  final List<LearningQuizQuestion> questions;
}

class LearningQuizDraft {
  const LearningQuizDraft({
    required this.subject,
    required this.grade,
    required this.title,
    required this.chapter,
    required this.durationMinutes,
    required this.isPublished,
    this.examType = 'CHAPTER_QUIZ',
    this.examYear,
    this.difficulty = 'Standard',
  });

  final String subject;
  final int grade;
  final String title;
  final String chapter;
  final int durationMinutes;
  final bool isPublished;
  final String examType;
  final String? examYear;
  final String difficulty;
}

class StudentExamPaper {
  const StudentExamPaper({
    required this.id,
    required this.title,
    this.titleAm,
    required this.subject,
    required this.examMode,
    required this.examYear,
    required this.durationMinutes,
    required this.questionCount,
    this.isComprehensive = false,
  });

  final String id;
  final String title;
  final String? titleAm;
  final String subject;
  final String examMode;
  final String examYear;
  final int durationMinutes;
  final int questionCount;
  final bool isComprehensive;
}

class StudentExamQuestion {
  const StudentExamQuestion({
    required this.id,
    required this.prompt,
    required this.options,
  });

  final String id;
  final String prompt;
  final List<String> options;
}

class StudentExamSession {
  const StudentExamSession({
    required this.sessionToken,
    required this.paper,
    required this.questions,
  });

  final String sessionToken;
  final StudentExamPaper paper;
  final List<StudentExamQuestion> questions;
}

class LearningQuizQuestionDraft {
  const LearningQuizQuestionDraft({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.explanation,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String? explanation;
}

class LearningQuizAnswer {
  const LearningQuizAnswer({
    required this.questionId,
    required this.answerIndex,
  });

  final String questionId;
  final int? answerIndex;
}

class LearningQuizReviewItem {
  const LearningQuizReviewItem({
    required this.questionId,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.answerIndex,
    this.explanation,
  });

  final String questionId;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final int? answerIndex;
  final String? explanation;
}

class LearningQuizResult {
  const LearningQuizResult({
    required this.id,
    required this.quizId,
    required this.score,
    required this.total,
    required this.percentage,
    required this.submittedAt,
    required this.review,
    this.studyPlan,
    this.isOffline = false,
  });

  final String id;
  final String quizId;
  final int score;
  final int total;
  final double percentage;
  final DateTime submittedAt;
  final List<LearningQuizReviewItem> review;
  final LearningStudyPlan? studyPlan;
  final bool isOffline;
}

class QuizAnswer {
  const QuizAnswer({required this.questionId, required this.answerIndex});

  final String questionId;
  final int answerIndex;
}

class QuizReviewItem {
  const QuizReviewItem({
    required this.questionId,
    required this.subject,
    required this.chapter,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.answerIndex,
    required this.explanation,
  });

  final String questionId;
  final String subject;
  final String chapter;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final int answerIndex;
  final String? explanation;
}

class QuizAttempt {
  const QuizAttempt({
    required this.id,
    required this.studentUserId,
    required this.subject,
    required this.assessment,
    this.assessmentAm,
    required this.score,
    required this.total,
    required this.percentage,
    required this.answers,
    required this.review,
    required this.completedAt,
    this.quizId,
    this.chapter,
    this.chapterAm,
    this.examType = 'CHAPTER_QUIZ',
    this.examYear,
    this.grade,
  });

  final String id;
  final String studentUserId;
  final String subject;
  final String assessment;
  final String? assessmentAm;
  final int score;
  final int total;
  final int percentage;
  final List<QuizAnswer> answers;
  final List<QuizReviewItem> review;
  final DateTime completedAt;
  final String? quizId;
  final String? chapter;
  final String? chapterAm;
  final String examType;
  final String? examYear;
  final int? grade;
}

class TeacherContributionSummary {
  const TeacherContributionSummary({
    required this.books,
    required this.quizzes,
    required this.pastExams,
    required this.videos,
    required this.studyPlans,
  });

  final int books;
  final int quizzes;
  final int pastExams;
  final int videos;
  final int studyPlans;
}

class StudyPlanDay {
  const StudyPlanDay({
    required this.day,
    required this.chapter,
    required this.tasks,
    this.focus = '',
    this.completed = false,
  });

  final int day;
  final String chapter;
  final List<String> tasks;
  final String focus;
  final bool completed;
}

class LearningStudyPlan {
  const LearningStudyPlan({
    required this.id,
    required this.studentUserId,
    required this.subject,
    required this.durationDays,
    required this.weakChapters,
    required this.days,
    required this.createdAt,
    this.teacherId,
    this.courseId,
    this.grade,
    this.weakTopic = '',
    this.attachedMaterialIds = const [],
    this.attachedVideoIds = const [],
    this.attachedQuizIds = const [],
    this.completedDays = const [],
    this.assignedBy = '',
    this.guidance = '',
    this.triggerScore,
    this.triggerAssessment,
  });

  final String id;
  final String studentUserId;
  final String subject;
  final int durationDays;
  final List<String> weakChapters;
  final List<StudyPlanDay> days;
  final DateTime createdAt;
  final String? teacherId;
  final String? courseId;
  final int? grade;
  final String weakTopic;
  final List<String> attachedMaterialIds;
  final List<String> attachedVideoIds;
  final List<String> attachedQuizIds;
  final List<int> completedDays;
  final String assignedBy;
  final String guidance;
  final double? triggerScore;
  final String? triggerAssessment;

  int get completedDayCount => {
        ...completedDays,
        ...days.where((day) => day.completed).map((day) => day.day),
      }.length;

  bool get isCompleted => completedDayCount >= durationDays;
}

class ParentLearningDashboard {
  const ParentLearningDashboard({
    required this.children,
    required this.linkRequests,
    required this.childData,
    required this.atRiskThreshold,
  });

  final List<ParentLinkedChild> children;
  final List<ParentLinkRequest> linkRequests;
  final Map<String, ParentChildLearningData> childData;
  final int atRiskThreshold;
}

class ParentLinkedChild {
  const ParentLinkedChild({
    required this.studentId,
    required this.username,
    required this.fullName,
    required this.school,
    required this.gradeSection,
    required this.gender,
    required this.atRiskCount,
    required this.overallAverage,
    required this.attemptsCount,
  });

  final String studentId;
  final String username;
  final String fullName;
  final String school;
  final String? gradeSection;
  final String? gender;
  final int atRiskCount;
  final double? overallAverage;
  final int attemptsCount;
}

class ParentLinkRequest {
  const ParentLinkRequest({
    required this.studentUsername,
    required this.studentFullName,
    required this.status,
    required this.createdAt,
  });

  final String studentUsername;
  final String studentFullName;
  final String status;
  final DateTime createdAt;
}

class ParentChildLearningData {
  const ParentChildLearningData({
    required this.attempts,
    required this.performance,
    required this.studyPlans,
    required this.attachedResources,
  });

  final List<QuizAttempt> attempts;
  final List<StudentChapterPerformance> performance;
  final List<LearningStudyPlan> studyPlans;
  final List<ParentStudyPlanResource> attachedResources;
}

class ParentStudyPlanResource {
  const ParentStudyPlanResource({
    required this.id,
    required this.title,
    required this.kind,
    required this.subject,
    required this.chapter,
  });

  final String id;
  final String title;
  final String kind;
  final String subject;
  final String chapter;
}

class StudentPerformance {
  const StudentPerformance({
    required this.studentUserId,
    required this.username,
    required this.fullName,
    required this.gradeSection,
    required this.averageScore,
    required this.atRisk,
    this.school = '',
    this.gender,
    this.attemptsCount = 0,
  });

  final String studentUserId;
  final String username;
  final String fullName;
  final String? gradeSection;
  final double? averageScore;
  final bool atRisk;
  final String school;
  final String? gender;
  final int attemptsCount;
}

class StudentChapterPerformance {
  const StudentChapterPerformance({
    required this.subject,
    required this.chapter,
    required this.score,
    required this.percentage,
    required this.masteryLevel,
    required this.attempts,
    required this.lastAttemptAt,
    this.examType = 'CHAPTER_QUIZ',
  });

  final String subject;
  final String chapter;
  final int score;
  final double percentage;
  final String masteryLevel;
  final int attempts;
  final DateTime lastAttemptAt;
  final String examType;
}

class TeacherStudentDetail {
  const TeacherStudentDetail({
    required this.student,
    required this.attempts,
    required this.performance,
    required this.studyPlans,
  });

  final StudentPerformance student;
  final List<QuizAttempt> attempts;
  final List<StudentChapterPerformance> performance;
  final List<LearningStudyPlan> studyPlans;
}

class TeacherStudyPlanQueueItem {
  const TeacherStudyPlanQueueItem({
    required this.studentUserId,
    required this.username,
    required this.fullName,
    required this.gradeSection,
    required this.grade,
    required this.subject,
    required this.assessment,
    required this.examType,
    required this.score,
    required this.total,
    required this.percentage,
    required this.weakChapter,
    required this.studyPlanExists,
  });

  final String studentUserId;
  final String username;
  final String fullName;
  final String gradeSection;
  final int grade;
  final String subject;
  final String assessment;
  final String examType;
  final int score;
  final int total;
  final double percentage;
  final String weakChapter;
  final bool studyPlanExists;
}

class TeacherAnalyticsMasteryBucket {
  const TeacherAnalyticsMasteryBucket({
    required this.count,
    required this.percentage,
  });

  final int count;
  final double percentage;
}

class TeacherAnalyticsAtRiskStudent {
  const TeacherAnalyticsAtRiskStudent({
    required this.studentUserId,
    required this.username,
    required this.fullName,
    required this.gradeSection,
    required this.subject,
    required this.assessment,
    required this.examType,
    required this.score,
    required this.total,
    required this.percentage,
    required this.weakChapter,
    required this.studyPlanExists,
  });

  final String studentUserId;
  final String username;
  final String fullName;
  final String gradeSection;
  final String subject;
  final String assessment;
  final String examType;
  final int score;
  final int total;
  final double percentage;
  final String weakChapter;
  final bool studyPlanExists;
}

class TeacherAnalyticsTopPerformer {
  const TeacherAnalyticsTopPerformer({
    required this.studentUserId,
    required this.username,
    required this.fullName,
    required this.gradeSection,
    required this.averageScore,
    required this.attemptsCount,
  });

  final String studentUserId;
  final String username;
  final String fullName;
  final String gradeSection;
  final double averageScore;
  final int attemptsCount;
}

class TeacherAnalyticsChapter {
  const TeacherAnalyticsChapter({
    required this.subject,
    required this.chapter,
    required this.averagePercentage,
    required this.attempts,
  });

  final String subject;
  final String chapter;
  final double averagePercentage;
  final int attempts;
}

class TeacherAnalyticsReport {
  const TeacherAnalyticsReport({
    required this.classAverage,
    required this.totalAttempts,
    required this.topPerformers,
    required this.atRiskStudents,
    required this.excellent,
    required this.good,
    required this.atRisk,
    required this.chapterBreakdown,
  });

  final double? classAverage;
  final int totalAttempts;
  final List<TeacherAnalyticsTopPerformer> topPerformers;
  final List<TeacherAnalyticsAtRiskStudent> atRiskStudents;
  final TeacherAnalyticsMasteryBucket excellent;
  final TeacherAnalyticsMasteryBucket good;
  final TeacherAnalyticsMasteryBucket atRisk;
  final List<TeacherAnalyticsChapter> chapterBreakdown;
}

class MaterialDraft {
  const MaterialDraft({
    required this.title,
    required this.type,
    required this.subject,
    required this.grade,
    required this.chapter,
    this.examYear,
    this.content,
    this.filePath,
    this.videoUrl,
  });

  final String title;
  final String type;
  final String subject;
  final String grade;
  final String chapter;
  final String? examYear;
  final String? content;
  final String? filePath;
  final String? videoUrl;
}

class QuestionDraft {
  const QuestionDraft({
    required this.subject,
    required this.grade,
    required this.chapter,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.explanation,
  });

  final String subject;
  final String grade;
  final String chapter;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String? explanation;
}

class QuizSubmission {
  const QuizSubmission({
    required this.subject,
    required this.assessment,
    required this.answers,
  });

  final String subject;
  final String assessment;
  final List<QuizAnswer> answers;
}

class LearningResult {
  const LearningResult({required this.attempt, this.studyPlan});

  final QuizAttempt attempt;
  final LearningStudyPlan? studyPlan;
}

class ExplanationResult {
  const ExplanationResult({
    required this.explanation,
    required this.source,
    this.modelUsed,
    this.cached = false,
    this.questionText,
    this.correctAnswer,
    this.studentChoice,
  });

  final String explanation;
  final String source;
  final String? modelUsed;
  final bool cached;
  final String? questionText;
  final String? correctAnswer;
  final String? studentChoice;
}

class SignedMaterialUpload {
  const SignedMaterialUpload({
    required this.path,
    required this.signedUrl,
    required this.token,
  });

  final String path;
  final String signedUrl;
  final String token;
}
