export const GRADE_8_SUBJECTS = [
  "Mathematics",
  "English",
  "General Science",
  "ሕብረተሰብ",
  "Citizenship",
  "አማርኛ",
] as const;

export const SAAMEP_PAST_EXAM_YEARS = [
  "2015 E.C.",
  "2016 E.C.",
  "2017 E.C.",
  "2018 E.C.",
  "2019 E.C.",
] as const;
export const SAAMEP_EXAM_MODES = ["mock_exam", "regional_exam"] as const;
export type SaamepExamMode = (typeof SAAMEP_EXAM_MODES)[number];

export const MATERIAL_TYPES = [
  "Textbook",
  "Reference Book",
  "PDF Notes",
  "Past Exam",
  "YouTube Lesson",
] as const;
export type LearningMaterialType = (typeof MATERIAL_TYPES)[number];

export interface LearningMaterial {
  id: string;
  materialId?: string;
  title: string;
  titleAm?: string | null;
  descriptionAm?: string | null;
  chapterAm?: string | null;
  type: LearningMaterialType;
  subject: string;
  grade: string;
  chapter: string;
  examYear: string | null;
  content: string | null;
  filePath: string | null;
  fileUrl: string | null;
  fileName: string | null;
  fileSize: number | null;
  mimeType: string | null;
  bookCategory: "textbook" | "recommendation" | "notes" | "past_exam" | null;
  chapterId?: string | null;
  gradeLevel?: 8 | null;
  authorOrSource?: string | null;
  materialType?: "textbook" | "recommendation" | "pdf_note" | "word_note" | null;
  fileFormat?: "pdf" | "docx" | "text" | null;
  contentJson?: Record<string, unknown> | null;
  fileSizeLabel?: string | null;
  isPublished?: boolean;
  progressPercent?: number;
  lastChapterIndex?: number;
  isCompleted?: boolean;
  lastReadAt?: string | null;
  sourceType: "upload" | "link" | null;
  videoUrl: string | null;
  createdBy: string;
  createdAt: string;
  updatedAt: string;
}

export interface LearningMaterialInput {
  title: string;
  titleAm?: string;
  descriptionAm?: string;
  chapterAm?: string;
  type: LearningMaterialType;
  subject: string;
  grade: string;
  chapter: string;
  examYear?: string;
  content?: string;
  filePath?: string;
  fileUrl?: string;
  fileName?: string;
  fileSize?: number;
  mimeType?: string;
  bookCategory?: "textbook" | "recommendation" | "notes" | "past_exam";
  chapterId?: string;
  authorOrSource?: string;
  materialType?: "textbook" | "recommendation" | "pdf_note" | "word_note";
  fileFormat?: "pdf" | "docx" | "text";
  contentJson?: Record<string, unknown>;
  fileSizeLabel?: string;
  isPublished?: boolean;
  sourceType?: "upload" | "link";
  videoUrl?: string;
}

export interface StudentMaterialProgress {
  id: string;
  studentId: string;
  materialId: string;
  lastChapterIndex: number;
  progressPercent: number;
  isCompleted: boolean;
  lastReadAt: string;
}

export interface StudentMaterialProgressInput {
  materialId: string;
  lastChapterIndex: number;
  progressPercent: number;
}

export interface LearningVideo {
  id: string;
  courseId: string;
  subject: string;
  teacherId: string;
  grade: 8;
  chapter: string;
  title: string;
  titleAm?: string | null;
  descriptionAm?: string | null;
  chapterAm?: string | null;
  description: string | null;
  videoUrl: string;
  thumbnailUrl: string;
  durationSeconds: number | null;
  createdAt: string;
}

export interface LearningVideoInput {
  subject: string;
  grade: 8;
  chapter: string;
  title: string;
  titleAm?: string;
  descriptionAm?: string;
  chapterAm?: string;
  description?: string;
  videoUrl: string;
  durationSeconds?: number;
}

export interface LearningVideoFilter {
  subject?: string;
  grade?: number;
}

export interface LearningQuestion {
  id: string;
  subject: string;
  grade: string;
  chapter: string;
  chapterAm?: string | null;
  prompt: string;
  promptAm?: string | null;
  options: string[];
  optionsAm?: string[] | null;
  correctIndex: number;
  explanation: string | null;
  createdBy: string;
  createdAt: string;
  updatedAt: string;
}

export interface LearningQuestionInput {
  subject: string;
  grade: string;
  chapter: string;
  chapterAm?: string;
  prompt: string;
  promptAm?: string;
  options: string[];
  optionsAm?: string[];
  correctIndex: number;
  explanation?: string;
}

export type QuizAnswerKey = "A" | "B" | "C" | "D";

export interface QuizQuestion {
  id: string;
  quizId: string;
  questionText: string;
  questionTextAm?: string | null;
  options: [string, string, string, string];
  optionsAm?: [string, string, string, string] | null;
  correctAnswer: QuizAnswerKey | null;
  explanation: string | null;
}

export interface QuizQuestionInput {
  questionText: string;
  questionTextAm?: string;
  options: [string, string, string, string];
  optionsAm?: [string, string, string, string];
  correctAnswer: QuizAnswerKey;
  explanation?: string;
}

export interface LearningQuiz {
  id: string;
  courseId: string;
  subject: string;
  teacherId: string;
  grade: 8;
  examType: "CHAPTER_QUIZ" | "PAST_EXAM";
  examYear: string | null;
  examMode?: "practice" | SaamepExamMode;
  isComprehensive?: boolean;
  title: string;
  titleAm?: string | null;
  chapter: string;
  chapterAm?: string | null;
  durationMinutes: number;
  difficulty: "Foundational" | "Standard" | "Advanced";
  isPublished: boolean;
  createdAt: string;
  questionCount?: number;
  questions?: QuizQuestion[];
}

export interface LearningQuizInput {
  subject: string;
  grade: 8;
  examType?: "CHAPTER_QUIZ" | "PAST_EXAM";
  examYear?: string;
  title: string;
  titleAm?: string;
  chapter: string;
  chapterAm?: string;
  durationMinutes: number;
  difficulty?: "Foundational" | "Standard" | "Advanced";
  isPublished: boolean;
  questions?: QuizQuestionInput[];
}

export interface QuizResultAnswer {
  questionId: string;
  answer: QuizAnswerKey | null;
}

export interface QuizResultReviewItem {
  questionId: string;
  questionText: string;
  questionTextAm?: string | null;
  options: [string, string, string, string];
  optionsAm?: string[] | null;
  correctAnswer: QuizAnswerKey;
  answer: QuizAnswerKey | null;
  explanation: string | null;
}

export interface LearningQuizResult {
  id: string;
  studentId: string;
  quizId: string;
  score: number;
  totalQuestions: number;
  percentage: number;
  submittedAt: string;
  answers: QuizResultAnswer[];
  review: QuizResultReviewItem[];
  studyPlan: StudyPlan | null;
}

export interface LearningQuizFilter {
  subject?: string;
  grade?: number;
  chapter?: string;
  examType?: "CHAPTER_QUIZ" | "PAST_EXAM";
  examMode?: "practice" | SaamepExamMode;
}

export interface StudentExamPaper {
  id: string;
  title: string;
  titleAm?: string | null;
  subject: string;
  examMode: SaamepExamMode;
  examYear: string;
  durationMinutes: number;
  questionCount: number;
  isComprehensive: boolean;
}

export interface StudentExamSession {
  sessionToken: string;
  paper: StudentExamPaper;
  questions: Array<{
    id: string;
    questionText: string;
    questionTextAm?: string | null;
    options: [string, string, string, string];
    optionsAm?: [string, string, string, string] | null;
  }>;
}

export interface QuizAnswer {
  questionId: string;
  answerIndex: number;
}

export interface QuizReviewItem {
  questionId: string;
  subject: string;
  chapter: string;
  prompt: string;
  options: string[];
  correctIndex: number;
  answerIndex: number;
  explanation: string | null;
}

export interface QuizAttempt {
  id: string;
  studentUserId: string;
  subject: string;
  assessment: string;
  assessmentAm?: string | null;
  score: number;
  total: number;
  percentage: number;
  answers: QuizAnswer[];
  review: QuizReviewItem[];
  completedAt: string;
  quizId?: string | null;
  chapter?: string | null;
  chapterAm?: string | null;
  examType?: "CHAPTER_QUIZ" | "PAST_EXAM";
  examYear?: string | null;
  grade?: 8 | null;
  examMode?: "practice" | "mock_exam" | "regional_exam";
  releaseStatus?: "pending_release" | "published" | "released";
  publishedByAdminId?: string | null;
  publishedAt?: string | null;
  releasedBy?: string | null;
  releasedAt?: string | null;
}

export interface QuizAttemptInput {
  subject: string;
  assessment: string;
  answers: QuizAnswer[];
}

export type RegionalResultReleaseStatus = "pending_release" | "published";

export interface RegionalResultFilter {
  year?: string;
  subject?: string;
  section?: string;
  releaseStatus?: RegionalResultReleaseStatus;
}

export interface RegionalAttemptRecord {
  id: string;
  student_id: string;
  student_username: string;
  roll_no: string | null;
  status: "Promoted" | "Needs Support";
  section: string;
  exam_year: string;
  subject: string;
  score: number;
  total_questions: number;
  percentage: number;
  release_status: RegionalResultReleaseStatus;
  published_at: string | null;
  published_by_admin_id: string | null;
  completed_at: string;
  source: "submitted_exam";
}

export interface OfficialRegionalResult {
  id: string;
  student_id: string;
  student_username: string;
  roll_no: string | null;
  status: "Promoted" | "Needs Support";
  section: string;
  exam_year: string;
  subject: string;
  score: number;
  total_questions: number;
  percentage: number;
  release_status: "published";
  published_at: string;
  published_by_admin_id: string;
  source: "admin_upload" | "submitted_exam";
}

export interface RegionalResultUploadInput {
  student_username?: string;
  roll_no?: string;
  exam_year: string;
  subject: string;
  score: number;
  total_questions: number;
}

export interface TeacherStudentSummary {
  studentUserId: string;
  username: string;
  fullName: string;
  school: string;
  gradeSection: string;
  gender: string | null;
  averageScore: number | null;
  attemptsCount: number;
  atRisk: boolean;
}

export interface TeacherStudentChapterPerformance {
  subject: string;
  chapter: string;
  score: number;
  percentage: number;
  masteryLevel: "Excellent" | "Good" | "At-Risk";
  attempts: number;
  lastAttemptAt: string;
  examType?: "CHAPTER_QUIZ" | "PAST_EXAM";
}

export interface TeacherStudentDetail {
  student: TeacherStudentSummary;
  attempts: QuizAttempt[];
  performance: TeacherStudentChapterPerformance[];
  studyPlans: StudyPlan[];
}

export interface TeacherAnalyticsFilter {
  subject?: string;
  grade?: number;
  assessmentType?: "QUIZZES" | "PAST_EXAMS";
}

export interface TeacherAnalyticsTopPerformer {
  studentUserId: string;
  username: string;
  fullName: string;
  gradeSection: string;
  averageScore: number;
  attemptsCount: number;
}

export interface TeacherAnalyticsAtRiskStudent {
  studentUserId: string;
  username: string;
  fullName: string;
  gradeSection: string;
  subject: string;
  assessment: string;
  examType: "CHAPTER_QUIZ" | "PAST_EXAM";
  score: number;
  total: number;
  percentage: number;
  weakChapter: string;
  studyPlanExists: boolean;
}

export interface TeacherAnalyticsChapter {
  subject: string;
  chapter: string;
  averagePercentage: number;
  attempts: number;
}

export interface TeacherAnalyticsMasteryBucket {
  count: number;
  percentage: number;
}

export interface TeacherAnalyticsReport {
  classAverage: number | null;
  totalAttempts: number;
  topPerformers: TeacherAnalyticsTopPerformer[];
  atRiskStudents: TeacherAnalyticsAtRiskStudent[];
  masteryDistribution: {
    excellent: TeacherAnalyticsMasteryBucket;
    good: TeacherAnalyticsMasteryBucket;
    atRisk: TeacherAnalyticsMasteryBucket;
  };
  chapterBreakdown: TeacherAnalyticsChapter[];
}

export interface TeacherStudyPlanQueueItem {
  studentUserId: string;
  username: string;
  fullName: string;
  gradeSection: string;
  grade: 8;
  subject: string;
  assessment: string;
  examType: "CHAPTER_QUIZ" | "PAST_EXAM";
  score: number;
  total: number;
  percentage: number;
  weakChapter: string;
  studyPlanExists: boolean;
}

export interface TeacherContributionSummary {
  books: number;
  quizzes: number;
  pastExams: number;
  videos: number;
  studyPlans: number;
}

export interface StudyPlanDay {
  day: number;
  chapter: string;
  focus: string;
  tasks: string[];
  completed: boolean;
}

export interface StudyPlan {
  id: string;
  studentUserId: string;
  teacherId: string | null;
  courseId: string | null;
  grade: 8 | null;
  subject: string;
  title?: string | null;
  titleAm?: string | null;
  durationDays: 3 | 7;
  weakChapters: string[];
  weakTopic: string;
  days: StudyPlanDay[];
  attachedMaterialIds: string[];
  attachedVideoIds: string[];
  attachedQuizIds: string[];
  completedDays: number[];
  assignedBy: string;
  createdAt: string;
  guidance?: string;
  weakTopicAmharic?: string;
  guidanceAmharic?: string;
  daysAmharic?: StudyPlanDay[];
  triggerScore?: number | null;
  triggerAssessment?: string | null;
}

export interface StudyPlanInput {
  studentUserId: string;
  subject: string;
  title?: string;
  titleAm?: string;
  durationDays: 3 | 7;
  weakChapters: string[];
  grade?: 8;
  weakTopic?: string;
  roadmapContent?: StudyPlanDay[];
  attachedMaterialIds?: string[];
  attachedVideoIds?: string[];
  attachedQuizIds?: string[];
  teacherId?: string | null;
  guidance?: string;
  weakTopicAmharic?: string;
  guidanceAmharic?: string;
  daysAmharic?: StudyPlanDay[];
  triggerScore?: number;
  triggerAssessment?: string;
}

export interface StudyPlanProgressInput {
  completedDays: number[];
}

export interface LearningFilter {
  subject?: string;
  grade?: string;
  chapter?: string;
  type?: LearningMaterialType;
}

export interface SignedUpload {
  path: string;
  signedUrl: string;
  token: string;
}

export interface StoredMaterialFile {
  filePath: string;
  fileUrl: string;
}

export interface ParentLearningDashboard {
  child: {
    id: string;
    username: string;
    fullName: string;
    gradeSection: string | null;
  };
  attempts: QuizAttempt[];
  studyPlans: StudyPlan[];
}

export interface ParentChildSummary {
  studentId: string;
  username: string;
  fullName: string;
  school: string;
  gradeSection: string | null;
  gender: string | null;
  atRiskCount: number;
  overallAverage: number | null;
  attemptsCount: number;
}

export interface ParentLinkRequestSummary {
  studentUsername: string;
  studentFullName: string;
  status: "Pending" | "Rejected";
  createdAt: string;
}
