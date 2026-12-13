import { z } from "zod";
import { HttpError } from "./errors";
import {
  GRADE_8_SUBJECTS,
  MATERIAL_TYPES,
  SAAMEP_EXAM_MODES,
  SAAMEP_PAST_EXAM_YEARS,
} from "./learning-models";

const username = z
  .string()
  .trim()
  .transform((value) => (value.startsWith("@") ? value.slice(1) : value))
  .pipe(
    z
      .string()
      .min(3)
      .max(32)
      .regex(
        /^[a-zA-Z0-9]+(?:[._-][a-zA-Z0-9]+)*$/,
        "Use letters and numbers with '.', '_' or '-' separators.",
      ),
  )
  .transform((value) => value.toLowerCase());
const password = z.string().min(12).max(128);
const nonEmpty = (maximum: number) => z.string().trim().min(1).max(maximum);

export const registerSchema = z
  .object({
    role: z.enum(["Student", "Parent"]),
    fullName: nonEmpty(120),
    username,
    email: z.string().trim().email().max(254).transform((value) => value.toLowerCase()),
    password,
    school: nonEmpty(120),
    gradeSection: z.string().trim().min(1).max(80).optional(),
    securityQuestion: nonEmpty(200),
    securityAnswer: z.string().trim().min(2).max(200),
    linkedStudentUsername: username.optional(),
    gender: z.enum(["Female", "Male", "Other", "Prefer not to say"]).optional(),
    proofReference: z.string().trim().min(1).max(255).optional(),
    parentId: z.string().trim().min(1).max(80).optional(),
  })
  .strict()
  .superRefine((input, ctx) => {
    if (
      input.role === "Student" &&
      (!input.gradeSection ||
        !/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(input.gradeSection))
    ) {
      ctx.addIssue({ code: "custom", path: ["gradeSection"], message: "Student registration is limited to Grade 8." });
    }
    if (input.role === "Parent" && !input.linkedStudentUsername) {
      ctx.addIssue({
        code: "custom",
        path: ["linkedStudentUsername"],
        message: "Parent registration requires the student's exact username.",
      });
    }
    if (input.role === "Student" && input.linkedStudentUsername) {
      ctx.addIssue({
        code: "custom",
        path: ["linkedStudentUsername"],
        message: "Only a parent can request a student link.",
      });
    }
    if (input.role === "Student" && (!input.gender || !input.proofReference)) {
      ctx.addIssue({
        code: "custom",
        path: [!input.gender ? "gender" : "proofReference"],
        message: "Student registration requires gender and an ID or proof reference.",
      });
    }
    if (input.role === "Parent" && !input.parentId) {
      ctx.addIssue({
        code: "custom",
        path: ["parentId"],
        message: "Parent registration requires a Parent ID.",
      });
    }
    if (input.role === "Parent" && input.gradeSection) {
      ctx.addIssue({
        code: "custom",
        path: ["gradeSection"],
        message: "gradeSection is only valid for a student account.",
      });
    }
  });

export const recoverySchema = z
  .object({ username, securityAnswer: z.string().trim().min(2).max(200), newPassword: password })
  .strict();
export const loginAttemptSchema = z.object({
  identifier: z.string().trim().min(3).max(254),
}).strict();
export const usernameQuerySchema = z.object({ username }).strict();
const accountStatusSchema = z
  .enum(["Pending", "Active", "Suspended", "Blocked", "Rejected"])
  .transform((status) => status === "Blocked" ? "Suspended" : status);

export const approvalSchema = z.object({
  approvalStatus: z.enum(["Active", "Suspended", "Blocked", "Rejected"])
    .transform((status) => status === "Blocked" ? "Suspended" : status),
}).strict();
export const userApprovalSchema = z.object({
  approvalStatus: z.enum(["Active", "Suspended", "Blocked", "Rejected"])
    .transform((status) => status === "Blocked" ? "Suspended" : status),
  gradeSection: z.string().trim().min(1).max(80).regex(
    /^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i,
    "Student grade must be Grade 8.",
  ).optional(),
}).strict();
export const adminUserFilterSchema = z.object({
  role: z.enum(["Student", "Teacher", "Parent", "Admin"]).optional(),
  status: accountStatusSchema.optional(),
  search: z.string().trim().max(100).optional(),
}).strict();
const optionalScoreQuery = z
  .string()
  .regex(/^\d{1,3}$/)
  .transform(Number)
  .pipe(z.number().int().min(0).max(100))
  .optional();
export const adminStudentFilterSchema = z.object({
  section: z.string().trim().max(80).optional(),
  gender: z.enum(["Female", "Male", "Other", "Prefer not to say"]).optional(),
  minScore: optionalScoreQuery,
  maxScore: optionalScoreQuery,
}).strict().superRefine((filter, ctx) => {
  if (
    filter.minScore !== undefined &&
    filter.maxScore !== undefined &&
    filter.minScore > filter.maxScore
  ) {
    ctx.addIssue({
      code: "custom",
      path: ["minScore"],
      message: "Minimum score cannot exceed maximum score.",
    });
  }
});
export const managedTeacherSchema = z.object({
  fullName: nonEmpty(120),
  username,
  email: z.string().trim().email().max(254).transform((value) => value.toLowerCase()),
  password,
  department: z.enum(GRADE_8_SUBJECTS),
}).strict();
export const adminUserUpdateSchema = z.object({
  fullName: nonEmpty(120),
  gradeSection: z.string().trim().min(1).max(80).nullable().optional(),
  gender: z.enum(["Female", "Male", "Other", "Prefer not to say"]).nullable().optional(),
  department: z.string().trim().max(120).nullable().optional(),
}).strict().superRefine((changes, ctx) => {
  if (
    typeof changes.gradeSection === "string" &&
    !/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(changes.gradeSection)
  ) {
    ctx.addIssue({
      code: "custom",
      path: ["gradeSection"],
      message: "Enter a valid Grade 8 section.",
    });
  }
});
export const completeCredentialSetupSchema = z.object({
  newPassword: password,
  securityQuestion: nonEmpty(200),
  securityAnswer: z.string().trim().min(2).max(200),
}).strict();
export const teacherProfileUpdateSchema = z.object({
  fullName: z.string().trim().min(1).max(120),
  specialization: z.enum(GRADE_8_SUBJECTS),
}).strict();
export const teacherSecurityQuestionSchema = z.object({
  securityQuestion: z.string().trim().min(1).max(200),
  securityAnswer: z.string().trim().min(2).max(200),
}).strict();
export const parentProfileUpdateSchema = z.object({
  fullName: nonEmpty(120),
  relation: nonEmpty(80),
}).strict();
export const parentSecurityQuestionSchema = z.object({
  securityQuestion: nonEmpty(200),
  securityAnswer: z.string().trim().min(2).max(200),
}).strict();
export const studentProfileUpdateSchema = z.object({
  fullName: nonEmpty(120),
}).strict();
export const studentSecurityQuestionSchema = z.object({
  securityQuestion: nonEmpty(200),
  securityAnswer: z.string().trim().min(2).max(200),
}).strict();
export const preferredLanguageSchema = z.object({
  preferredLanguage: z.enum(["en", "am"]),
}).strict();
export const adminPasswordResetSchema = z.object({
  newPassword: password,
}).strict();
export const parentStudentLinkSchema = z.object({
  parentUserId: z.string().uuid(),
  studentUserId: z.string().uuid(),
}).strict();
export const parentLinkRequestSchema = z.object({
  studentUsername: username,
}).strict();
export const studentScoreSchema = z.object({
  studentUserId: z.string().uuid(),
  subject: nonEmpty(120),
  assessment: nonEmpty(160),
  score: z.number().finite().min(0).max(100000),
  maximumScore: z.number().finite().positive().max(100000),
}).strict().refine((value) => value.score <= value.maximumScore, {
  path: ["score"],
  message: "Score cannot exceed the maximum score.",
});
export const studentScoresImportSchema = z.object({
  scores: z.array(studentScoreSchema).min(1).max(500),
}).strict();
export const platformSettingsSchema = z.object({
  atRiskThreshold: z.number().int().min(0).max(100),
  approvalRequired: z.boolean(),
  sessionCacheMinutes: z.number().int().min(5).max(10080),
}).strict();
export const resetConfirmationSchema = z.object({
  confirmation: z.literal("RESET DEMO SCORES"),
}).strict();
const learningText = (maximum: number) => z.string().trim().min(1).max(maximum);
const learningMaterialInputSchema = z.object({
  title: learningText(160),
  titleAm: learningText(160).optional(),
  descriptionAm: z.string().trim().max(12000).optional(),
  chapterAm: learningText(120).optional(),
  type: z.enum(MATERIAL_TYPES),
  subject: learningText(120),
  grade: learningText(40),
  chapter: learningText(120),
  examYear: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
  content: z.string().trim().max(12000).optional(),
  filePath: z.string().trim().max(512).optional(),
  fileUrl: z.string().url().max(2048).optional(),
  fileName: z.string().trim().max(180).optional(),
  fileSize: z.number().int().nonnegative().max(100 * 1024 * 1024).optional(),
  mimeType: z.string().trim().max(120).optional(),
  bookCategory: z.enum(["textbook", "recommendation", "notes", "past_exam"]).optional(),
  sourceType: z.enum(["upload", "link"]).optional(),
  videoUrl: z.string().url().max(2048).optional(),
}).strict().superRefine((material, ctx) => {
  if (material.type === "YouTube Lesson" && !material.videoUrl) {
    ctx.addIssue({ code: "custom", path: ["videoUrl"], message: "A YouTube URL is required." });
  }
  if (material.type === "PDF Notes" && !material.filePath && !material.content) {
    ctx.addIssue({ code: "custom", path: ["filePath"], message: "A PDF upload or study-note text is required." });
  }
});
export const learningMaterialSchema = learningMaterialInputSchema;
export const learningMaterialFilterSchema = z.object({
  subject: z.string().trim().max(120).optional(),
  grade: z.string().trim().max(40).optional(),
  chapter: z.string().trim().max(120).optional(),
  type: z.enum(MATERIAL_TYPES).optional(),
}).strict();
export const studentBookFilterSchema = z.object({
  type: z.enum(["textbook", "recommendation", "pdf_note", "word_note"]).optional(),
  chapterId: z.string().trim().max(120).optional(),
  q: z.string().trim().max(120).optional(),
}).strict();
export const studentSubjectContentFilterSchema = z.object({
  type: z.enum([
    "textbook",
    "recommendation",
    "pdf_note",
    "word_note",
    "pdf",
    "word",
    "chapter_quiz",
    "past_exam",
    "quiz",
  ]).optional(),
  year: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
  chapterId: z.string().trim().max(120).optional(),
}).strict();
export const studentExamFilterSchema = z.object({
  examMode: z.enum(SAAMEP_EXAM_MODES),
  examYear: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
}).strict();
export const studentExamUnlockSchema = z.object({
  pin: z.string().trim().max(80).optional(),
  ethicsCertified: z.boolean().optional(),
}).strict();
export const studentExamSubmissionSchema = z.object({
  sessionToken: z.string().min(20).max(2048),
  answers: z.array(z.object({
    questionId: z.string().uuid(),
    answer: z.enum(["A", "B", "C", "D"]).nullable(),
  }).strict()).min(1).max(100),
}).strict();
export const studentMaterialProgressSchema = z.object({
  lastChapterIndex: z.number().int().min(0).max(1000),
  progressPercent: z.number().finite().min(0).max(100),
}).strict();
export const learningVideoFilterSchema = z.object({
  subject: z.string().trim().max(120).optional(),
  grade: z.coerce.number().int().refine((grade) => grade === 8).optional(),
}).strict();
export const learningVideoSchema = z.object({
  subject: learningText(120),
  grade: z.literal(8),
  chapter: learningText(120),
  title: learningText(160),
  titleAm: learningText(160).optional(),
  descriptionAm: z.string().trim().max(2000).optional(),
  chapterAm: learningText(120).optional(),
  description: z.string().trim().max(2000).optional(),
  videoUrl: z.string().trim().min(1).max(2048),
  durationSeconds: z.number().int().min(1).max(86400).optional(),
}).strict();
export const materialUploadSchema = z.object({
  title: learningText(160),
  titleAm: learningText(160).optional(),
  descriptionAm: z.string().trim().max(12000).optional(),
  chapterAm: learningText(120).optional(),
  type: z.enum(MATERIAL_TYPES),
  subject: learningText(120),
  grade: learningText(40),
  chapter: learningText(120),
  examYear: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
  bookCategory: z.enum(["textbook", "recommendation", "notes", "past_exam"]),
}).strict();
export const materialLinkSchema = materialUploadSchema.extend({
  url: z.string().trim().url().max(2048),
}).strict();
const learningQuestionBase = z.object({
  subject: learningText(120),
  grade: learningText(40),
  chapter: learningText(120),
  prompt: learningText(2000),
  promptAm: learningText(2000).optional(),
  options: z.array(learningText(500)).min(2).max(6),
  optionsAm: z.array(learningText(500)).min(2).max(6).optional(),
  correctIndex: z.number().int().min(0).max(5),
  explanation: z.string().trim().max(4000).optional(),
});
export const learningQuestionSchema = learningQuestionBase.strict().superRefine((question, ctx) => {
  if (question.correctIndex >= question.options.length) {
    ctx.addIssue({ code: "custom", path: ["correctIndex"], message: "The answer key must match an option." });
  }
});
export const quizAttemptSchema = z.object({
  subject: learningText(120),
  assessment: learningText(160),
  answers: z.array(z.object({
    questionId: z.string().uuid(),
    answerIndex: z.number().int().min(-1).max(5),
  }).strict()).min(1).max(100),
}).strict().superRefine((attempt, ctx) => {
  const ids = attempt.answers.map((answer) => answer.questionId);
  if (new Set(ids).size !== ids.length) {
    ctx.addIssue({ code: "custom", path: ["answers"], message: "Each question may be answered once." });
  }
});

const regionalYear = z.enum(SAAMEP_PAST_EXAM_YEARS);
const regionalSubject = z.enum(GRADE_8_SUBJECTS);
export const regionalResultFilterSchema = z.object({
  year: regionalYear.optional(),
  exam_year: regionalYear.optional(),
  subject: regionalSubject.optional(),
  section: z.string().trim().min(1).max(80).optional(),
  release_status: z.enum(["pending_release", "published"]).optional(),
}).strict().superRefine((filter, ctx) => {
  if (filter.year && filter.exam_year && filter.year !== filter.exam_year) {
    ctx.addIssue({
      code: "custom",
      path: ["exam_year"],
      message: "year and exam_year must match when both are provided.",
    });
  }
}).transform(({ year, exam_year, ...filter }) => ({
  ...filter,
  year: exam_year ?? year,
}));
export const regionalResultsPublishSchema = z.union([
  z.object({
    attemptIds: z.array(z.string().uuid()).min(1).max(500),
  }).strict(),
  z.object({
    year: regionalYear.optional(),
    subject: regionalSubject,
    section: z.string().trim().min(1).max(80).optional(),
  }).strict(),
]);
const regionalUploadRecord = z.object({
  student_username: z.string().trim().min(1).max(80).optional(),
  username: z.string().trim().min(1).max(80).optional(),
  roll_no: z.string().trim().min(1).max(80).optional(),
  exam_year: regionalYear.optional(),
  year: regionalYear.optional(),
  subject: regionalSubject,
  score: z.number().int().min(0).max(1000),
  total_questions: z.number().int().min(1).max(1000),
}).strict().superRefine((record, ctx) => {
  if (!record.student_username && !record.username && !record.roll_no) {
    ctx.addIssue({
      code: "custom",
      path: ["student_username"],
      message: "Provide student_username or roll_no.",
    });
  }
  if (record.exam_year && record.year && record.exam_year !== record.year) {
    ctx.addIssue({
      code: "custom",
      path: ["exam_year"],
      message: "year and exam_year must match when both are provided.",
    });
  }
  if (!record.exam_year && !record.year) {
    ctx.addIssue({
      code: "custom",
      path: ["exam_year"],
      message: "Provide exam_year.",
    });
  }
  if (record.score > record.total_questions) {
    ctx.addIssue({ code: "custom", path: ["score"], message: "Score cannot exceed total_questions." });
  }
}).transform(({ student_username, username, exam_year, year, ...record }) => ({
  ...record,
  student_username: student_username ?? username,
  exam_year: exam_year ?? year!,
}));
export const regionalResultsUploadSchema = z.array(regionalUploadRecord).min(1).max(1000);
export const regionalResultsUploadJsonSchema = z.union([
  regionalResultsUploadSchema,
  regionalUploadRecord,
  z.object({ records: regionalResultsUploadSchema }).strict(),
  z.object({ csv: z.string().min(1).max(1024 * 1024) }).strict(),
]);
const studyPlanDaySchema = z.object({
  day: z.number().int().min(1).max(7),
  chapter: learningText(120),
  focus: learningText(240),
  tasks: z.array(learningText(500)).min(1).max(8),
  completed: z.boolean().default(false),
}).strict();
export const studyPlanSchema = z.object({
  studentUserId: z.string().uuid(),
  subject: learningText(120),
  title: learningText(160).optional(),
  titleAm: learningText(160).optional(),
  durationDays: z.union([z.literal(3), z.literal(7)]),
  weakChapters: z.array(learningText(120)).min(1).max(12),
  grade: z.literal(8).optional(),
  weakTopic: learningText(240).optional(),
  roadmapContent: z.array(studyPlanDaySchema).max(7).optional(),
  attachedMaterialIds: z.array(z.string().uuid()).max(40).optional(),
  attachedVideoIds: z.array(z.string().uuid()).max(40).optional(),
  attachedQuizIds: z.array(z.string().uuid()).max(40).optional(),
  guidance: learningText(1000).optional(),
  weakTopicAmharic: learningText(240).optional(),
  guidanceAmharic: learningText(1000).optional(),
  daysAmharic: z.array(studyPlanDaySchema).max(7).optional(),
  triggerScore: z.number().min(0).max(100).optional(),
  triggerAssessment: learningText(160).optional(),
}).strict().superRefine((plan, ctx) => {
  if (plan.roadmapContent &&
      plan.roadmapContent.length !== plan.durationDays) {
    ctx.addIssue({
      code: "custom",
      path: ["roadmapContent"],
      message: "The roadmap must include one entry for each plan day.",
    });
  }
  if (plan.daysAmharic && plan.daysAmharic.length !== plan.durationDays) {
    ctx.addIssue({
      code: "custom",
      path: ["daysAmharic"],
      message: "Amharic roadmap must include one entry for each plan day.",
    });
  }
});
export const studyPlanIdSchema = z.string().uuid();
export const studyPlanProgressSchema = z.object({
  completedDays: z.array(z.number().int().min(1).max(7)).max(7),
}).strict();
export const questionExplanationSchema = z.object({
  attemptId: z.string().uuid(),
  studentChoice: z.union([
    z.enum(["A", "B", "C", "D"]),
    z.literal(""),
  ]).optional(),
}).strict();
const quizQuestionInputSchema = z.object({
  questionText: learningText(2000),
  questionTextAm: learningText(2000).optional(),
  options: z.tuple([
    learningText(500),
    learningText(500),
    learningText(500),
    learningText(500),
  ]),
  optionsAm: z.tuple([
    learningText(500),
    learningText(500),
    learningText(500),
    learningText(500),
  ]).optional(),
  correctAnswer: z.enum(["A", "B", "C", "D"]),
  explanation: z.string().trim().max(4000).optional(),
}).strict();
export const quizQuestionSchema = quizQuestionInputSchema;
export const learningQuizSchema = z.object({
  subject: z.enum(GRADE_8_SUBJECTS),
  grade: z.literal(8),
  examType: z.enum(["CHAPTER_QUIZ", "PAST_EXAM"]).default("CHAPTER_QUIZ"),
  examYear: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
  title: learningText(160),
  titleAm: learningText(160).optional(),
  chapter: learningText(120),
  chapterAm: learningText(120).optional(),
  durationMinutes: z.number().int().min(1).max(180),
  difficulty: z.enum(["Foundational", "Standard", "Advanced"]).default("Standard"),
  isPublished: z.boolean(),
  questions: z.array(quizQuestionInputSchema).max(100).optional(),
}).strict().superRefine((quiz, ctx) => {
  if (quiz.examType === "PAST_EXAM" && !quiz.examYear) {
    ctx.addIssue({
      code: "custom",
      path: ["examYear"],
      message: "Exam year is required for a past exam.",
    });
  }
});
export const learningQuizUpdateSchema = z.object({
  subject: z.enum(GRADE_8_SUBJECTS).optional(),
  grade: z.literal(8).optional(),
  examType: z.enum(["CHAPTER_QUIZ", "PAST_EXAM"]).optional(),
  examYear: z.enum(SAAMEP_PAST_EXAM_YEARS).optional(),
  title: learningText(160).optional(),
  titleAm: learningText(160).optional(),
  chapter: learningText(120).optional(),
  chapterAm: learningText(120).optional(),
  durationMinutes: z.number().int().min(1).max(180).optional(),
  difficulty: z.enum(["Foundational", "Standard", "Advanced"]).optional(),
  isPublished: z.boolean().optional(),
}).strict().refine((value) => Object.keys(value).length > 0, {
  message: "At least one quiz field is required.",
});
export const learningQuizFilterSchema = z.object({
  subject: z.enum(GRADE_8_SUBJECTS).optional(),
  grade: z.coerce.number().int().refine((value) => value === 8).optional(),
  chapter: z.string().trim().max(120).optional(),
  examType: z.enum(["CHAPTER_QUIZ", "PAST_EXAM"]).optional(),
  examMode: z.enum(["practice", ...SAAMEP_EXAM_MODES]).optional(),
}).strict();
export const teacherAnalyticsFilterSchema = z.object({
  subject: z.enum(GRADE_8_SUBJECTS).optional(),
  grade: z.coerce.number().int().refine((value) => value === 8).optional(),
  assessmentType: z.enum(["QUIZZES", "PAST_EXAMS"]).optional(),
}).strict();
export const learningQuizSubmissionSchema = z.object({
  answers: z.array(z.object({
    questionId: z.string().uuid(),
    answer: z.enum(["A", "B", "C", "D"]).nullable(),
  }).strict()).min(1).max(100),
}).strict().superRefine((value, ctx) => {
  const ids = value.answers.map((answer) => answer.questionId);
  if (new Set(ids).size !== ids.length) {
    ctx.addIssue({ code: "custom", path: ["answers"], message: "Each question may be answered once." });
  }
});
export const learningQuizExplanationSchema = z.object({
  resultId: z.string().uuid().optional(),
  attemptId: z.string().uuid().optional(),
  studentChoice: z.union([z.enum(["A", "B", "C", "D"]), z.literal("")]),
}).strict().refine(
  (input) => Boolean(input.resultId) !== Boolean(input.attemptId),
);

export function parseQuizBody<T>(schema: z.ZodType<T>, body: unknown): T {
  const result = schema.safeParse(body);
  if (!result.success) {
    throw new HttpError(400, "VALIDATION_ERROR", "Please fill all required fields");
  }
  return result.data;
}

export function parseBody<T>(schema: z.ZodType<T>, body: unknown): T {
  const result = schema.safeParse(body);
  if (!result.success) throw new HttpError(400, "VALIDATION_ERROR", "Request data is invalid.");
  return result.data;
}

export function parseIdempotencyKey(value: string | undefined): string {
  const key = value?.trim();
  if (!key || key.length < 8 || key.length > 128 || !/^[a-zA-Z0-9._:-]+$/.test(key)) {
    throw new HttpError(400, "IDEMPOTENCY_KEY_REQUIRED", "A valid Idempotency-Key header is required.");
  }
  return key;
}
