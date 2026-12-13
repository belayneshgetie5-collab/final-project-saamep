import assert from "node:assert/strict";
import { test } from "node:test";
import {
  learningQuizSchema,
  learningQuizUpdateSchema,
  learningQuizSubmissionSchema,
  studentSubjectContentFilterSchema,
  learningVideoSchema,
  parseQuizBody,
  quizQuestionSchema,
  teacherAnalyticsFilterSchema,
} from "../src/domain/validation";
import {
  LearningQuestion,
  LearningQuiz,
  QuizQuestion,
} from "../src/domain/learning-models";
import { scoreLearningQuiz } from "../src/domain/quiz-scoring";
import { extractYouTubeVideoId, youtubeThumbnailUrl } from "../src/domain/youtube";
import { LearningService } from "../src/application/learning-service";
import {
  AdminRepository,
  AuthRepository,
  LearningRepository,
} from "../src/application/ports";
import { AdminUser } from "../src/domain/admin-models";
import { HttpError } from "../src/domain/errors";
import { UserProfile } from "../src/domain/models";
import { GroqExplanationAdapter } from "../src/infrastructure/groq-adapter";

test("quiz metadata accepts Grade 8 only and supported subjects", () => {
  const quiz: LearningQuiz = {
    id: "quiz-id",
    courseId: "Mathematics",
    subject: "Mathematics",
    teacherId: "teacher-id",
    grade: 8,
    examType: "CHAPTER_QUIZ",
    examYear: null,
    title: "Number systems",
    chapter: "Chapter 1",
    durationMinutes: 10,
    difficulty: "Standard",
    isPublished: false,
    createdAt: new Date().toISOString(),
  };
  assert.equal(learningQuizSchema.safeParse({
    subject: quiz.subject,
    grade: quiz.grade,
    title: quiz.title,
    chapter: quiz.chapter,
    durationMinutes: quiz.durationMinutes,
    isPublished: quiz.isPublished,
  }).success, true);
  for (const year of [
    "2015 E.C.",
    "2016 E.C.",
    "2017 E.C.",
    "2018 E.C.",
    "2019 E.C.",
  ]) {
    assert.equal(learningQuizSchema.safeParse({
      subject: quiz.subject,
      grade: 8,
      examType: "PAST_EXAM",
      examYear: year,
      title: `Grade 8 Ministry Practice ${year}`,
      chapter: "Comprehensive review",
      durationMinutes: 90,
      isPublished: true,
    }).success, true);
  }
  assert.equal(learningQuizSchema.safeParse({
    subject: quiz.subject,
    grade: 8,
    examType: "PAST_EXAM",
    examYear: "School Midterm",
    title: "Unsupported year",
    chapter: "Comprehensive review",
    durationMinutes: 60,
    isPublished: false,
  }).success, false);
  assert.equal(learningQuizUpdateSchema.safeParse({
    examYear: "2020 E.C.",
  }).success, false);
  assert.equal(studentSubjectContentFilterSchema.safeParse({
    type: "past_exam",
    year: "School Midterm",
  }).success, false);
  assert.equal(learningQuizSchema.safeParse({
    subject: quiz.subject,
    grade: 9,
    title: quiz.title,
    chapter: quiz.chapter,
    durationMinutes: quiz.durationMinutes,
    isPublished: false,
  }).success, false);
  assert.equal(learningQuizSchema.safeParse({
    subject: quiz.subject,
    grade: quiz.grade,
    examType: "PAST_EXAM",
    title: "2016 E.C. Ministry Exam",
    chapter: "2016 E.C.",
    durationMinutes: 60,
    isPublished: false,
  }).success, false);
  assert.equal(learningQuizSchema.safeParse({
    subject: quiz.subject,
    grade: quiz.grade,
    examType: "PAST_EXAM",
    examYear: "2016 E.C.",
    title: "2016 E.C. Ministry Exam",
    chapter: "2016 E.C.",
    durationMinutes: 60,
    isPublished: false,
  }).success, true);
});

test("student subject catalog returns the six adapted subjects and live counts for the assigned grade", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const users = {
    findByFirebaseUid: async () => student,
  } as unknown as AuthRepository;
  const learning = {
    listMaterials: async () => [
      { subject: "ሕብረተሰብ", type: "Textbook" },
      { subject: "ሕብረተሰብ", type: "Past Exam" },
      { subject: "አማርኛ", type: "Reference Book" },
    ],
    listQuizzes: async (filter: { examType: string }) =>
      filter.examType === "CHAPTER_QUIZ"
        ? [{ subject: "ሕብረተሰብ" }]
        : [],
    listVideos: async () => [{ subject: "አማርኛ" }],
    listQuizAttempts: async () => [],
  } as unknown as LearningRepository;
  const service = new LearningService(
    users,
    learning,
    {} as AdminRepository,
    null,
  );

  const catalog = await service.getStudentSubjectCatalog("student-uid");
  assert.deepEqual(catalog.map((item) => item.subject), [
    "Mathematics",
    "English",
    "General Science",
    "ሕብረተሰብ",
    "Citizenship",
    "አማርኛ",
  ]);
  assert.deepEqual(catalog.map((item) => item.courseId), [
    "Mathematics",
    "English",
    "General Science",
    "ሕብረተሰብ",
    "Citizenship",
    "አማርኛ",
  ]);
  assert.deepEqual(catalog[3].counts, {
    books: 1,
    quizzes: 1,
    pastExams: 1,
    videos: 0,
  });
  assert.equal(catalog[5].counts.books, 1);
  assert.equal(catalog[5].counts.videos, 1);

  const grade8Student: UserProfile = {
    ...student,
    grade_section: "Grade 8 - A",
  };
  const grade8Service = new LearningService(
    {
      findByFirebaseUid: async () => grade8Student,
    } as unknown as AuthRepository,
    learning,
    {} as AdminRepository,
    null,
  );
  const grade8Catalog =
    await grade8Service.getStudentSubjectCatalog("student-uid");
  assert.deepEqual(grade8Catalog.map((item) => item.courseId), [
    "Mathematics",
    "English",
    "General Science",
    "ሕብረተሰብ",
    "Citizenship",
    "አማርኛ",
  ]);
});

test("student analytics separates Excellent, Good, and At-Risk at the specified boundaries", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const users = {
    findByFirebaseUid: async () => student,
  } as unknown as AuthRepository;
  const learning = {
    listQuizAttempts: async () => [
      { id: "math-past-1", subject: "Mathematics", percentage: 80, examType: "PAST_EXAM", grade: 8 },
      { id: "math-past-2", subject: "Mathematics", percentage: 79, examType: "PAST_EXAM", grade: 8 },
      {
        id: "english-chapter-1",
        subject: "English",
        percentage: 50,
        examType: "CHAPTER_QUIZ",
        grade: 8,
        review: [
          { subject: "English", chapter: "Unit 1", answerIndex: 1, correctIndex: 1 },
          { subject: "English", chapter: "Unit 1", answerIndex: 0, correctIndex: 1 },
        ],
      },
      { id: "english-chapter-2", subject: "English", percentage: 79, examType: "CHAPTER_QUIZ", grade: 8 },
      { id: "amharic-chapter-1", subject: "አማርኛ", percentage: 49, examType: "CHAPTER_QUIZ", grade: 8 },
      { id: "amharic-chapter-2", subject: "አማርኛ", percentage: 50, examType: "CHAPTER_QUIZ", grade: 8 },
    ],
    listOfficialRegionalResults: async () => [],
    listStudentChapterPerformance: async () => [
      {
        subject: "Mathematics",
        chapter: "Chapter 1",
        percentage: 60,
        attempts: 2,
      },
    ],
  } as unknown as LearningRepository;
  const service = new LearningService(
    users,
    learning,
    {} as AdminRepository,
    null,
  );

  const analytics = await service.getStudentAnalytics("student-uid");
  assert.equal(analytics.totalAttempts, 6);
  assert.equal(analytics.overallAverage, 64.5);
  assert.equal(analytics.ministryExamReadiness, 79.5);
  assert.equal(analytics.ministryExamAttempts, 2);
  assert.deepEqual(analytics.masteryDistribution, {
    excellent: 1,
    good: 4,
    atRisk: 1,
  });
  assert.equal(analytics.subjectMastery[0].average, 79.5);
  assert.equal(analytics.subjectMastery[0].status, "Good");
  assert.equal(analytics.subjectMastery[1].average, 64.5);
  assert.equal(analytics.subjectMastery[1].status, "Good");
  assert.equal(analytics.subjectMastery[5].subject, "አማርኛ");
  assert.equal(analytics.subjectMastery[5].average, 49.5);
  assert.equal(analytics.subjectMastery[5].status, "At-Risk");
  assert.equal(analytics.subjectMastery[3].average, 0);
  assert.equal(analytics.subjectMastery[3].status, "Not Started");
  assert.deepEqual(analytics.chapterMastery, [
    {
      subject: "Mathematics",
      chapter: "Chapter 1",
      average: 60,
      attempts: 2,
      status: "Good",
    },
    {
      subject: "English",
      chapter: "Unit 1",
      average: 50,
      attempts: 1,
      status: "Good",
    },
  ]);
});

test("student analytics reports zero readiness and mastery with no recorded attempts", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const service = new LearningService(
    { findByFirebaseUid: async () => student } as unknown as AuthRepository,
    {
      listQuizAttempts: async () => [],
      listOfficialRegionalResults: async () => [],
      listStudentChapterPerformance: async () => [],
    } as unknown as LearningRepository,
    {} as AdminRepository,
    null,
  );

  const analytics = await service.getStudentAnalytics("student-uid");
  assert.equal(analytics.overallAverage, 0);
  assert.equal(analytics.ministryExamReadiness, 0);
  assert.equal(analytics.ministryExamAttempts, 0);
  assert.equal(analytics.subjectMastery.length, 6);
  assert(analytics.subjectMastery.every(
    (subject) => subject.average === 0 && subject.status === "Not Started",
  ));
});

test("manual MCQs require all four options and a valid answer key", () => {
  assert.equal(quizQuestionSchema.safeParse({
    questionText: "Question?",
    options: ["One", "Two", "Three", "Four"],
    correctAnswer: "B",
  }).success, true);
  assert.equal(quizQuestionSchema.safeParse({
    questionText: "Question?",
    options: ["One", "Two", "Three"],
    correctAnswer: "D",
  }).success, false);
});

test("quiz create validation returns the required-fields message", () => {
  assert.throws(
    () => parseQuizBody(learningQuizSchema, {
      subject: "Mathematics",
      grade: 8,
      title: "",
      chapter: "",
      durationMinutes: 10,
      isPublished: false,
    }),
    /Please fill all required fields/,
  );
});

test("quiz submissions reject duplicate answers and score below 50 as At-Risk", () => {
  assert.equal(learningQuizSubmissionSchema.safeParse({
    answers: [
      { questionId: "123e4567-e89b-42d3-a456-426614174000", answer: "A" },
      { questionId: "123e4567-e89b-42d3-a456-426614174000", answer: "B" },
    ],
  }).success, false);

  const questions: QuizQuestion[] = [
    { id: "one", quizId: "quiz", questionText: "One?", options: ["A", "B", "C", "D"], correctAnswer: "A", explanation: null },
    { id: "two", quizId: "quiz", questionText: "Two?", options: ["A", "B", "C", "D"], correctAnswer: "B", explanation: null },
    { id: "three", quizId: "quiz", questionText: "Three?", options: ["A", "B", "C", "D"], correctAnswer: "C", explanation: null },
    { id: "four", quizId: "quiz", questionText: "Four?", options: ["A", "B", "C", "D"], correctAnswer: "D", explanation: null },
  ];
  assert.deepEqual(
    scoreLearningQuiz(questions, [
      { questionId: "one", answer: "A" },
      { questionId: "two", answer: "A" },
      { questionId: "three", answer: "A" },
      { questionId: "four", answer: "A" },
    ]),
    {
      score: 1,
      totalQuestions: 4,
      percentage: 25,
      masteryLevel: "At-Risk",
    },
  );
  assert.equal(
    scoreLearningQuiz(
      questions,
      questions.map((question) => ({
        questionId: question.id,
        answer: question.correctAnswer,
      })),
    ).masteryLevel,
    "Excellent",
  );
});

test("a below-50 published quiz result creates a score-scaled distinct plan for its chapter", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const quiz: LearningQuiz = {
    id: "quiz-id",
    courseId: "Mathematics",
    subject: "Mathematics",
    teacherId: "teacher-id",
    grade: 8,
    examType: "CHAPTER_QUIZ",
    examYear: null,
    title: "Fractions",
    chapter: "Chapter 2",
    durationMinutes: 10,
    difficulty: "Standard",
    isPublished: true,
    createdAt: "",
  };
  const question: QuizQuestion = {
    id: "question-id",
    quizId: quiz.id,
    questionText: "Choose the correct answer",
    options: ["A", "B", "C", "D"],
    correctAnswer: "B",
    explanation: null,
  };
  let assignedPlan: Record<string, unknown> | null = null;
  let percentage = 0;
  const users = {
    findByFirebaseUid: async () => student,
    findById: async () => student,
  } as unknown as AuthRepository;
  const learning = {
    getQuiz: async () => quiz,
    listQuizQuestions: async () => [question],
    listMaterials: async () => [],
    listVideos: async () => [],
    createLearningQuizResult: async () => ({
      id: "result-id",
      studentId: student.id,
      quizId: quiz.id,
      score: percentage,
      totalQuestions: 1,
      percentage,
      submittedAt: "",
      answers: [{ questionId: question.id, answer: "A" }],
      review: [],
      studyPlan: null,
    }),
    createStudyPlan: async (_authorId: string, input: Record<string, unknown>) => {
      assignedPlan = input;
      return { id: "plan-id" };
    },
  } as unknown as LearningRepository;
  const service = new LearningService(
    users,
    learning,
    {} as AdminRepository,
    null,
  );

  const result = await service.submitLearningQuiz("student-uid", quiz.id, [
    { questionId: question.id, answer: "A" },
  ]);
  assert.equal(result.studyPlan?.id, "plan-id");
  assert.equal(assignedPlan?.durationDays, 7);
  assert.deepEqual(assignedPlan?.weakChapters, ["Chapter 2"]);
  assert.equal(assignedPlan?.grade, 8);
  assert.equal(assignedPlan?.triggerScore, 0);
  assert.equal(assignedPlan?.triggerAssessment, "Fractions");
  assert.deepEqual(assignedPlan?.attachedQuizIds, ["quiz-id"]);
  assert.match(String(assignedPlan?.guidanceAmharic), /የተመደቡትን/);
  assert.equal(Array.isArray(assignedPlan?.daysAmharic), true);
  assert.match(
    String((assignedPlan?.daysAmharic as Array<{ focus: string }>)[0].focus),
    /የጽንሰ ሀሳብ/,
  );

  percentage = 49;
  await service.submitLearningQuiz("student-uid", quiz.id, [
    { questionId: question.id, answer: "A" },
  ]);
  assert.equal(assignedPlan?.durationDays, 3);
  assert.equal(assignedPlan?.triggerScore, 49);
});

test("Explain This returns the cached answer and reports a clear offline miss", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const quiz: LearningQuiz = {
    id: "quiz-id",
    courseId: "Mathematics",
    subject: "Mathematics",
    teacherId: "teacher-id",
    grade: 8,
    examType: "CHAPTER_QUIZ",
    examYear: null,
    title: "Numbers",
    chapter: "Chapter 1",
    durationMinutes: 10,
    difficulty: "Standard",
    isPublished: true,
    createdAt: "",
  };
  const result = {
    id: "result-id",
    studentId: student.id,
    quizId: quiz.id,
    score: 0,
    totalQuestions: 1,
    percentage: 0,
    submittedAt: "",
    answers: [],
    review: [{
      questionId: "question-id",
      questionText: "Question?",
      options: ["A", "B", "C", "D"],
      correctAnswer: "B",
      answer: "A",
      explanation: null,
    }],
    studyPlan: null,
  };
  const question: QuizQuestion = {
    id: "question-id",
    quizId: quiz.id,
    questionText: "Question?",
    options: ["A", "B", "C", "D"],
    correctAnswer: "B",
    explanation: null,
  };
  const users = {
    findByFirebaseUid: async () => student,
  } as unknown as AuthRepository;
  let cachedChoice: string | undefined;
  const cachedLearning = {
    getLearningQuizResult: async () => result,
    getCachedQuizExplanation: async (_questionId: string, choice: string) => {
      cachedChoice = choice;
      return { explanation: "Cached remediation.", modelUsed: "llama-3.3-70b-versatile" };
    },
  } as unknown as LearningRepository;
  const cachedService = new LearningService(
    users,
    cachedLearning,
    {} as AdminRepository,
    {
      explain: async () => {
        throw new Error("Groq must not be called for a cache hit.");
      },
    },
  );
  const cached = await cachedService.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    result.id,
    "A",
  );
  assert.equal(cached.source, "cached");
  assert.equal(cached.explanation, "Cached remediation.");
  assert.equal(cached.modelUsed, "llama-3.3-70b-versatile");
  assert.equal(cached.cached, true);
  assert.equal(cachedChoice, "A");

  const saved: Array<[string, string, string, string, string]> = [];
  const explanationCache = new Map<string, { explanation: string; modelUsed: string }>();
  const generatedLearning = {
    getLearningQuizResult: async () => result,
    getCachedQuizExplanation: async (
      questionId: string,
      choice: string,
      language: string,
    ) => explanationCache.get(`${questionId}:${choice}:${language}`) ?? null,
    getQuizQuestion: async () => question,
    getQuiz: async () => quiz,
    cacheQuizExplanation: async (
      questionId: string,
      choice: string,
      explanation: string,
      modelUsed: string,
      language: string,
    ) => {
      saved.push([questionId, choice, explanation, modelUsed, language]);
      explanationCache.set(`${questionId}:${choice}:${language}`, { explanation, modelUsed });
    },
  } as unknown as LearningRepository;
  const generatedLanguages: string[] = [];
  const generatedService = new LearningService(
    users,
    generatedLearning,
    {} as AdminRepository,
    {
      modelUsed: "test-model",
      explain: async ({ studentAnswer, language }) => {
        generatedLanguages.push(language);
        return `${language} remediation for ${studentAnswer}.`;
      },
    },
  );
  const generated = await generatedService.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    result.id,
    "A",
  );
  assert.equal(generated.explanation, "en remediation for A.");
  assert.equal(generated.cached, false);
  assert.deepEqual(saved, [[question.id, "A", "en remediation for A.", "test-model", "en"]]);
  const amharic = await generatedService.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    result.id,
    "A",
    undefined,
    "am",
  );
  const englishAgain = await generatedService.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    result.id,
    "A",
  );
  assert.equal(amharic.explanation, "am remediation for A.");
  assert.equal(englishAgain.cached, true);
  assert.equal(explanationCache.size, 2);
  assert.deepEqual(generatedLanguages, ["en", "am"]);

  const offlineLearning = {
    getLearningQuizResult: async () => result,
    getCachedQuizExplanation: async () => null,
    getQuizQuestion: async () => question,
    getQuiz: async () => quiz,
  } as unknown as LearningRepository;
  const offlineService = new LearningService(
    users,
    offlineLearning,
    {} as AdminRepository,
    null,
  );
  await assert.rejects(
    () => offlineService.explainLearningQuizQuestion(
      "student-uid",
      question.id,
      result.id,
      "A",
    ),
    (error: unknown) =>
      error instanceof HttpError &&
      error.code === "AI_UNAVAILABLE" &&
      error.message.includes("Check Internet Connection"),
  );
});

test("legacy quiz attempts explain a selected answer through the shared cache", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    full_name: "Student",
    email: "student@example.test",
    username: "student",
    role: "Student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const attempt = {
    id: "attempt-id",
    studentUserId: student.id,
    subject: "Mathematics",
    assessment: "Additional chapter practice",
    score: 1,
    total: 1,
    percentage: 100,
    answers: [{ questionId: "question-id", answerIndex: 1 }],
    review: [{
      questionId: "question-id",
      subject: "Mathematics",
      chapter: "Chapter 1",
      prompt: "What is 1 + 1?",
      options: ["1", "2", "3", "4"],
      correctIndex: 1,
      answerIndex: 1,
      explanation: null,
    }],
    completedAt: "",
    quizId: null,
    grade: 8,
  };
  const question: LearningQuestion = {
    id: "question-id",
    subject: "Mathematics",
    grade: "Grade 8",
    chapter: "Chapter 1",
    prompt: "What is 1 + 1?",
    options: ["1", "2", "3", "4"],
    correctIndex: 1,
    explanation: null,
    createdBy: "teacher-id",
    createdAt: "",
    updatedAt: "",
  };
  const saved: Array<[string, string, string, string, string]> = [];
  const learning = {
    getQuizAttempt: async () => attempt,
    getQuestions: async () => [question],
    getCachedQuizExplanation: async () => null,
    cacheQuizExplanation: async (
      questionId: string,
      choice: string,
      explanation: string,
      modelUsed: string,
      language: string,
    ) => saved.push([questionId, choice, explanation, modelUsed, language]),
  } as unknown as LearningRepository;
  const service = new LearningService(
    { findByFirebaseUid: async () => student } as unknown as AuthRepository,
    learning,
    {} as AdminRepository,
    {
      modelUsed: "test-model",
      explain: async ({ studentAnswer }) => `Remediation for ${studentAnswer}.`,
    },
  );

  const response = await service.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    undefined,
    "B",
    attempt.id,
  );

  assert.equal(response.explanation, "Remediation for 2.");
  assert.equal(response.correctAnswer, "2");
  assert.equal(response.studentChoice, "B");
  assert.deepEqual(saved, [[question.id, "B", response.explanation, "test-model", "en"]]);
});

test("Groq cache miss sends an authenticated request and stores model output", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const result = {
    id: "result-id",
    studentId: student.id,
    quizId: "quiz-id",
    score: 0,
    totalQuestions: 1,
    percentage: 0,
    submittedAt: "",
    answers: [],
    review: [{
      questionId: "question-id",
      questionText: "Question?",
      options: ["A", "B", "C", "D"],
      correctAnswer: "B",
      answer: "A",
      explanation: null,
    }],
    studyPlan: null,
  };
  const question: QuizQuestion = {
    id: "question-id",
    quizId: "quiz-id",
    questionText: "Question?",
    options: ["A", "B", "C", "D"],
    correctAnswer: "B",
    explanation: null,
  };
  const quiz: LearningQuiz = {
    id: "quiz-id",
    courseId: "Mathematics",
    subject: "Mathematics",
    teacherId: "teacher-id",
    grade: 8,
    examType: "CHAPTER_QUIZ",
    examYear: null,
    title: "Numbers",
    chapter: "Chapter 1",
    durationMinutes: 10,
    difficulty: "Standard",
    isPublished: true,
    createdAt: "",
  };
  let requestCount = 0;
  const adapter = new GroqExplanationAdapter(
    "test-groq-key",
    "test-model",
    async (url, init) => {
      requestCount++;
      assert.equal(url, "https://api.groq.com/openai/v1/chat/completions");
      assert.equal(new Headers(init?.headers).get("authorization"), "Bearer test-groq-key");
      const requestBody = JSON.parse(String(init?.body)) as {
        model: string;
        messages: Array<{ role: string; content: string }>;
      };
      assert.equal(requestBody.model, "test-model");
      assert.match(requestBody.messages[1].content, /correctAnswer/);
      return new Response(JSON.stringify({
        choices: [{ message: { content: "1. Compare the choices. 2. B is correct." } }],
      }), { status: 200 });
    },
  );
  const saved: string[][] = [];
  const learning = {
    getLearningQuizResult: async () => result,
    getCachedQuizExplanation: async () => null,
    getQuizQuestion: async () => question,
    getQuiz: async () => quiz,
    cacheQuizExplanation: async (...values: string[]) => saved.push(values),
  } as unknown as LearningRepository;
  const service = new LearningService(
    { findByFirebaseUid: async () => student } as unknown as AuthRepository,
    learning,
    {} as AdminRepository,
    adapter,
  );

  const response = await service.explainLearningQuizQuestion(
    "student-uid",
    question.id,
    result.id,
    "A",
  );
  assert.equal(response.explanation, "1. Compare the choices. 2. B is correct.");
  assert.equal(response.modelUsed, "test-model");
  assert.equal(response.cached, false);
  assert.equal(requestCount, 1);
  assert.deepEqual(saved, [[question.id, "A", response.explanation, "test-model", "en"]]);
});

test("Groq network failures become a clean 503 connection message", async () => {
  const adapter = new GroqExplanationAdapter(
    "test-groq-key",
    "test-model",
    async () => {
      throw new TypeError("network unavailable");
    },
  );
  await assert.rejects(
    () => adapter.explain({
      grade: "Grade 8",
      subject: "Mathematics",
      chapter: "Chapter 1",
      question: "Question?",
      options: ["A", "B"],
      correctAnswer: "A",
      studentAnswer: "B",
    }),
    (error: unknown) =>
      error instanceof HttpError &&
      error.status === 503 &&
      error.message === "Check Internet Connection",
  );
});

test("Groq explanations request natural Ethiopian Amharic in Ethiopic script", async () => {
  let systemPrompt = "";
  const adapter = new GroqExplanationAdapter(
    "test-groq-key",
    "test-model",
    async (_url, init) => {
      const requestBody = JSON.parse(String(init?.body)) as {
        messages: Array<{ role: string; content: string }>;
      };
      systemPrompt =
        requestBody.messages.find((message) => message.role === "system")?.content ?? "";
      return new Response(JSON.stringify({
        choices: [{ message: { content: "የሂሳብ ማብራሪያ" } }],
      }), { status: 200 });
    },
  );

  await adapter.explain({
    grade: "Grade 8",
    subject: "Mathematics",
    chapter: "Chapter 1",
    question: "What is 1 + 1?",
    options: ["1", "2", "3", "4"],
    correctAnswer: "2",
    studentAnswer: "1",
    language: "am",
  });

  assert.match(systemPrompt, /natural Ethiopian Amharic/);
  assert.match(systemPrompt, /Ethiopic script/);
});

test("video metadata accepts supported grades and valid YouTube URL forms", () => {
  const videoUrls = [
    "https://www.youtube.com/watch?v=abcdefghijk",
    "https://youtu.be/abcdefghijk",
    "https://youtube.com/embed/abcdefghijk",
    "https://youtube.com/shorts/abcdefghijk",
  ];
  for (const videoUrl of videoUrls) {
    assert.equal(extractYouTubeVideoId(videoUrl), "abcdefghijk");
    assert.equal(
      youtubeThumbnailUrl(videoUrl),
      "https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg",
    );
    assert.equal(learningVideoSchema.safeParse({
      subject: "Mathematics",
      grade: 8,
      chapter: "Fractions",
      title: "Video lesson",
      videoUrl,
    }).success, true);
  }
  assert.equal(
    learningVideoSchema.safeParse({
      subject: "Mathematics",
      grade: 9,
      chapter: "Fractions",
      title: "Video lesson",
      videoUrl: videoUrls[0],
    }).success,
    false,
  );
  assert.equal(
    extractYouTubeVideoId("https://youtube.com.attacker.invalid/watch?v=abcdefghijk"),
    null,
  );
  assert.equal(
    extractYouTubeVideoId("https://youtube.com/watch?v=short"),
    null,
  );
});

test("teacher student performance is school-scoped, active, Grade 8, and result-backed", async () => {
  const teacher: UserProfile = {
    id: "teacher-id",
    firebase_uid: "teacher-uid",
    role: "Teacher",
    full_name: "Teacher",
    username: "teacher",
    school: "MAU Community School",
    status: "Active",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const students = [
    { id: "other-grade", username: "grade9", grade_section: "Grade 9 - A", status: "Active", school: teacher.school, gender: "Female" },
    { id: "grade-8", username: "grade8", grade_section: "Grade 8 - B", status: "Active", school: teacher.school, gender: "Male" },
    { id: "grade-9", username: "grade9", grade_section: "Grade 9 - A", status: "Active", school: teacher.school, gender: null },
    { id: "other-school", username: "other", grade_section: "Grade 8 - A", status: "Active", school: "Other School", gender: null },
    { id: "suspended", username: "suspended", grade_section: "Grade 8 - A", status: "Suspended", school: teacher.school, gender: null },
  ] as unknown as AdminUser[];
  const attempt = {
    id: "attempt-id",
    studentUserId: "grade-8",
    subject: "Mathematics",
    assessment: "Chapter 1 quiz",
    score: 1,
    total: 4,
    percentage: 25,
    answers: [],
    review: [],
    completedAt: "2025-01-01T00:00:00.000Z",
  };
  const users = {
    findByFirebaseUid: async () => teacher,
  } as unknown as AuthRepository;
  const admin = {
    listUsers: async () => students,
  } as unknown as AdminRepository;
  const learning = {
    listQuizAttempts: async (studentId: string) =>
      studentId === "grade-8" ? [attempt] : [],
    listStudentChapterPerformance: async (studentId: string) =>
      studentId === "grade-8"
        ? [{
            subject: "Mathematics",
            chapter: "Chapter 1",
            score: 1,
            percentage: 25,
            masteryLevel: "At-Risk" as const,
            attempts: 1,
            lastAttemptAt: attempt.completedAt,
          }]
        : [],
    listStudyPlans: async () => [],
  } as unknown as LearningRepository;
  const service = new LearningService(users, learning, admin, null);

  const result = await service.getTeacherStudents("teacher-uid");
  assert.deepEqual(result.map((student) => student.studentUserId), ["grade-8"]);
  assert.equal(result[0].averageScore, 25);
  assert.equal(result[0].attemptsCount, 1);
  assert.equal(result[0].atRisk, true);
  assert.equal(result[0].gender, "Male");

  const detail = await service.getTeacherStudentPerformance("teacher-uid", "grade-8");
  assert.equal(detail.attempts.length, 1);
  assert.equal(detail.performance[0].chapter, "Chapter 1");
  await assert.rejects(
    () => service.getTeacherStudentPerformance("teacher-uid", "other-school"),
    (error: unknown) =>
      error instanceof HttpError && error.code === "STUDENT_NOT_FOUND",
  );
});

test("teacher analytics filters assessments and aggregates risk, mastery, and ranking", async () => {
  const teacher: UserProfile = {
    id: "teacher-id",
    firebase_uid: "teacher-uid",
    role: "Teacher",
    full_name: "Teacher",
    username: "teacher",
    school: "MAU Community School",
    status: "Active",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const accounts = [
    { id: "grade-8-weak", username: "grade8weak", full_name: "Student Eight", grade_section: "Grade 8 - A", status: "Active", school: teacher.school },
    { id: "grade-8", username: "grade8", full_name: "Student Eight", grade_section: "Grade 8 - B", status: "Active", school: teacher.school },
    { id: "grade-9", username: "grade9", full_name: "Student Nine", grade_section: "Grade 9 - A", status: "Active", school: teacher.school },
  ] as unknown as AdminUser[];
  const attempts = {
    "grade-8-weak": [{
      id: "quiz-result",
      studentUserId: "grade-8-weak",
      subject: "Mathematics",
      assessment: "Chapter 1 quiz",
      score: 1,
      total: 4,
      percentage: 25,
      answers: [],
      review: [{
        questionId: "question-1",
        subject: "Mathematics",
        chapter: "Chapter 1",
        prompt: "Question?",
        options: ["A", "B", "C", "D"],
        correctIndex: 1,
        answerIndex: 0,
      }],
      completedAt: "2025-01-01T00:00:00.000Z",
      quizId: "quiz-1",
      chapter: "Chapter 1",
      examType: "CHAPTER_QUIZ" as const,
      grade: 8 as const,
    }],
    "grade-8": [{
      id: "exam-result",
      studentUserId: "grade-8",
      subject: "Mathematics",
      assessment: "2016 E.C. Ministry Exam",
      score: 4,
      total: 4,
      percentage: 100,
      answers: [],
      review: [],
      completedAt: "2025-01-02T00:00:00.000Z",
      quizId: "exam-1",
      chapter: "2016 E.C.",
      examType: "PAST_EXAM" as const,
      examYear: "2016 E.C.",
      grade: 8 as const,
    }],
  };
  const users = {
    findByFirebaseUid: async () => teacher,
  } as unknown as AuthRepository;
  const admin = {
    listUsers: async () => accounts,
  } as unknown as AdminRepository;
  const learning = {
    listQuizAttempts: async (studentId: string) =>
      attempts[studentId as keyof typeof attempts] ?? [],
    listStudentChapterPerformance: async (studentId: string) =>
      studentId === "grade-8-weak"
        ? [{
            subject: "Mathematics",
            chapter: "Chapter 1",
            score: 1,
            percentage: 25,
            masteryLevel: "At-Risk" as const,
            attempts: 1,
            lastAttemptAt: "2025-01-01T00:00:00.000Z",
            examType: "CHAPTER_QUIZ" as const,
          }]
        : studentId === "grade-8"
          ? [{
              subject: "Mathematics",
              chapter: "2016 E.C.",
              score: 4,
              percentage: 100,
              masteryLevel: "Excellent" as const,
              attempts: 1,
              lastAttemptAt: "2025-01-02T00:00:00.000Z",
              examType: "PAST_EXAM" as const,
            }]
        : [],
    listStudyPlans: async (studentId: string) =>
      studentId === "grade-8-weak"
        ? [{ subject: "Mathematics", weakChapters: ["Chapter 1"] }]
        : [],
  } as unknown as LearningRepository;
  const service = new LearningService(users, learning, admin, null);

  assert.equal(teacherAnalyticsFilterSchema.safeParse({
    grade: "8",
    assessmentType: "QUIZZES",
  }).success, true);
  assert.equal(teacherAnalyticsFilterSchema.safeParse({ grade: "9" }).success, false);
  assert.equal(teacherAnalyticsFilterSchema.safeParse({ grade: "9" }).success, false);
  assert.equal(teacherAnalyticsFilterSchema.safeParse({
    assessmentType: "VIDEOS",
  }).success, false);

  const all = await service.getTeacherAnalytics("teacher-uid", {});
  assert.equal(all.totalAttempts, 2);
  assert.equal(all.classAverage, 62.5);
  assert.equal(all.masteryDistribution.excellent.count, 1);
  assert.equal(all.masteryDistribution.atRisk.count, 1);
  assert.equal(all.topPerformers[0].studentUserId, "grade-8");
  assert.equal(all.atRiskStudents[0].studentUserId, "grade-8-weak");
  assert.equal(all.atRiskStudents[0].studyPlanExists, true);

  const quizzes = await service.getTeacherAnalytics("teacher-uid", {
    assessmentType: "QUIZZES",
    grade: 8,
  });
  assert.equal(quizzes.totalAttempts, 1);
  assert.equal(quizzes.atRiskStudents[0].studentUserId, "grade-8-weak");

  const exams = await service.getTeacherAnalytics("teacher-uid", {
    assessmentType: "PAST_EXAMS",
    grade: 8,
  });
  assert.equal(exams.totalAttempts, 1);
  assert.equal(exams.topPerformers[0].studentUserId, "grade-8");
  assert.equal(exams.atRiskStudents.length, 0);

  const empty = await service.getTeacherAnalytics("teacher-uid", {
    subject: "English",
  });
  assert.equal(empty.totalAttempts, 0);
  assert.equal(empty.classAverage, null);
  assert.equal(empty.masteryDistribution.atRisk.percentage, 0);
});

test("teacher study-plan queue includes only Grade 8 attempts below 50%", async () => {
  const teacher: UserProfile = {
    id: "teacher-id",
    firebase_uid: "teacher-uid",
    role: "Teacher",
    full_name: "Teacher",
    username: "teacher",
    school: "MAU Community School",
    status: "Active",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const students = [
    { id: "other-grade", username: "grade9", full_name: "Student Nine", grade_section: "Grade 9 - A", status: "Active", school: teacher.school },
    { id: "grade-8", username: "grade8", full_name: "Student Eight", grade_section: "Grade 8 - B", status: "Active", school: teacher.school },
    { id: "grade-9", username: "grade9", full_name: "Student Nine", grade_section: "Grade 9 - A", status: "Active", school: teacher.school },
  ] as unknown as AdminUser[];
  const attempt = (studentUserId: string, percentage: number, chapter: string) => ({
    id: `${studentUserId}-${percentage}`,
    studentUserId,
    subject: "Mathematics",
    assessment: `${chapter} quiz`,
    score: percentage,
    total: 100,
    percentage,
    answers: [],
    review: [],
    completedAt: "2025-01-01T00:00:00.000Z",
    chapter,
    examType: "CHAPTER_QUIZ" as const,
  });
  const users = {
    findByFirebaseUid: async () => teacher,
  } as unknown as AuthRepository;
  const admin = {
    listUsers: async () => students,
  } as unknown as AdminRepository;
  const learning = {
    listQuizAttempts: async (studentId: string) => {
      if (studentId === "grade-8") return [attempt(studentId, 25, "Geometry")];
      return [];
    },
    listStudyPlans: async (studentId: string) =>
      studentId === "grade-8"
        ? [{ subject: "Mathematics", weakChapters: ["Geometry"] }]
        : [],
  } as unknown as LearningRepository;
  const service = new LearningService(users, learning, admin, null);

  const queue = await service.getTeacherStudyPlanQueue("teacher-uid");
  assert.deepEqual(
    queue.map((item) => [item.studentUserId, item.percentage, item.weakChapter]),
    [["grade-8", 25, "Geometry"]],
  );
  assert.equal(queue[0].studyPlanExists, true);
});

test("parent study-plan reads deny a student without an active owned link", async () => {
  const parent: UserProfile = {
    id: "parent-id",
    firebase_uid: "parent-uid",
    role: "Parent",
    full_name: "A Parent",
    username: "parent.one",
    school: "MAU Community School",
    status: "Active",
    security_question: "Question?",
    security_answer_hash: "hashed-answer",
    created_at: new Date().toISOString(),
    updated_at: new Date().toISOString(),
  };
  let studyPlanReads = 0;
  const users = {
    findByFirebaseUid: async () => parent,
  } as unknown as AuthRepository;
  const admin = {
    listParentStudentLinks: async () => [],
    listUsers: async () => [],
  } as unknown as AdminRepository;
  const learning = {
    listStudyPlans: async () => {
      studyPlanReads += 1;
      return [];
    },
  } as unknown as LearningRepository;
  const service = new LearningService(users, learning, admin, null);

  await assert.rejects(
    service.getParentChildStudyPlans("parent-uid", "unlinked-student-id"),
    (error: unknown) =>
      error instanceof HttpError &&
      error.status === 403 &&
      error.code === "PARENT_STUDENT_LINK_REQUIRED",
  );
  assert.equal(studyPlanReads, 0);
});

test("regional exam unlock validates the session PIN and omits answer keys", async () => {
  const student: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Grade Eight Student",
    username: "student",
    school: "MAU Community School",
    status: "Active",
    grade_section: "Grade 8 - A",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const quiz: LearningQuiz = {
    id: "regional-science-2018",
    courseId: "General Science",
    subject: "General Science",
    teacherId: "teacher-id",
    grade: 8,
    examType: "PAST_EXAM",
    examYear: "2018 E.C.",
    examMode: "regional_exam",
    title: "Grade 8 Regional Science Exam",
    chapter: "Regional examination",
    durationMinutes: 60,
    difficulty: "Advanced",
    isPublished: true,
    createdAt: "",
  };
  const question: QuizQuestion = {
    id: "question-id",
    quizId: quiz.id,
    questionText: "Which process produces food in green plants?",
    options: ["Respiration", "Photosynthesis", "Digestion", "Evaporation"],
    correctAnswer: "B",
    explanation: "Chlorophyll captures light energy.",
  };
  const learning = {
    listQuizzes: async () => [quiz],
    getQuiz: async (id: string) => id === quiz.id ? quiz : null,
    listQuizQuestions: async (_id: string, includeAnswerKey: boolean) => {
      assert.equal(includeAnswerKey, false);
      return [question];
    },
  } as unknown as LearningRepository;
  const service = new LearningService(
    { findByFirebaseUid: async () => student } as unknown as AuthRepository,
    learning,
    {} as AdminRepository,
    null,
  );
  const pinKey = "SAAMEP_EXAM_PIN_SCI_2018";
  const previousPin = process.env[pinKey];
  const previousSessionPin = process.env.SAAMEP_EXAM_SESSION_PIN;
  const previousSecret = process.env.SAAMEP_EXAM_SESSION_SECRET;
  process.env[pinKey] = "test-science-pin";
  delete process.env.SAAMEP_EXAM_SESSION_PIN;
  process.env.SAAMEP_EXAM_SESSION_SECRET = "test-session-secret";
  try {
    assert.deepEqual(
      await service.listStudentExams("student-uid", "regional_exam", "2018 E.C."),
      [{
        id: quiz.id,
        title: quiz.title,
        subject: quiz.subject,
        examMode: "regional_exam",
        examYear: "2018 E.C.",
        durationMinutes: quiz.durationMinutes,
        questionCount: 0,
        isComprehensive: false,
      }],
    );
    await assert.rejects(
      service.unlockStudentExam("student-uid", quiz.id, {
        pin: "wrong",
        ethicsCertified: true,
      }),
      (error: unknown) =>
        error instanceof HttpError && error.code === "EXAM_PIN_INVALID",
    );
    await assert.rejects(
      service.unlockStudentExam("student-uid", quiz.id, {
        pin: "test-science-pin",
        ethicsCertified: false,
      }),
      (error: unknown) =>
        error instanceof HttpError && error.code === "EXAM_ETHICS_REQUIRED",
    );
    const session = await service.unlockStudentExam("student-uid", quiz.id, {
      pin: "test-science-pin",
      ethicsCertified: true,
    });
    assert.equal(session.questions.length, 1);
    assert.deepEqual(Object.keys(session.questions[0]).sort(), [
      "id",
      "options",
      "questionText",
    ]);
  } finally {
    if (previousPin === undefined) delete process.env[pinKey];
    else process.env[pinKey] = previousPin;
    if (previousSessionPin === undefined) {
      delete process.env.SAAMEP_EXAM_SESSION_PIN;
    } else {
      process.env.SAAMEP_EXAM_SESSION_PIN = previousSessionPin;
    }
    if (previousSecret === undefined) {
      delete process.env.SAAMEP_EXAM_SESSION_SECRET;
    } else {
      process.env.SAAMEP_EXAM_SESSION_SECRET = previousSecret;
    }
  }
});
