import assert from "node:assert/strict";
import express, { ErrorRequestHandler, RequestHandler } from "express";
import { test } from "node:test";
import { AdminService } from "../src/application/admin-service";
import { createAuthRouter } from "../src/application/http/auth-routes";
import { createRequireIdentity } from "../src/application/http/auth-middleware";
import { createAdminRouter } from "../src/application/http/admin-routes";
import { createLearningRouter } from "../src/application/http/learning-routes";
import { LearningService } from "../src/application/learning-service";
import {
  AdminProfileMirror,
  AdminRepository,
  AuthRepository,
  IdentityProvider,
  LearningRepository,
  PasswordHasher,
} from "../src/application/ports";
import { HttpError, asHttpError } from "../src/domain/errors";
import { localizeMessage, selectLanguage } from "../src/domain/language";
import { LearningQuiz, QuizQuestion } from "../src/domain/learning-models";
import { UserProfile } from "../src/domain/models";

const now = new Date().toISOString();
const student: UserProfile = {
  id: "student-id",
  firebase_uid: "student-token",
  role: "Student",
  full_name: "Grade Eight Student",
  username: "student.eight",
  school: "MAU Community School",
  status: "Active",
  grade_section: "Grade 8",
  security_question: "Question?",
  security_answer_hash: "bcrypt-hash",
  created_at: now,
  updated_at: now,
};
const parent: UserProfile = {
  ...student,
  id: "parent-id",
  firebase_uid: "parent-token",
  role: "Parent",
  username: "parent.one",
  grade_section: null,
};
const admin: UserProfile = {
  ...student,
  id: "admin-id",
  firebase_uid: "admin-token",
  role: "Admin",
  username: "admin.one",
  grade_section: null,
};
const quiz: LearningQuiz = {
  id: "quiz-id",
  courseId: "Mathematics",
  subject: "Mathematics",
  teacherId: "teacher-id",
  grade: 8,
  examType: "CHAPTER_QUIZ",
  examYear: null,
  title: "Number Systems",
  chapter: "Chapter 1",
  durationMinutes: 10,
  difficulty: "Standard",
  isPublished: true,
  createdAt: now,
};
const quizQuestion: QuizQuestion = {
  id: "question-id",
  quizId: quiz.id,
  questionText: "Which number is even?",
  questionTextAm: "ከቁጥሮቹ ውስጥ ጥንድ የሆነው የትኛው ነው?",
  options: ["1", "2", "3", "5"],
  optionsAm: ["1", "2", "3", "5"],
  correctAnswer: "B",
  explanation: "Two can be divided by two without a remainder.",
};

function createSecurityApp() {
  const profiles = new Map<string, UserProfile>([
    [student.firebase_uid, student],
    [parent.firebase_uid, parent],
    [admin.firebase_uid, admin],
    ["pending-token", { ...student, firebase_uid: "pending-token", status: "Pending" }],
    ["rejected-token", { ...student, firebase_uid: "rejected-token", status: "Rejected" }],
    ["suspended-token", { ...student, firebase_uid: "suspended-token", status: "Suspended" }],
  ]);
  const authRepository = {
    findByFirebaseUid: async (uid: string) => profiles.get(uid) ?? null,
  } as unknown as AuthRepository;
  const adminRepository = {
    listUsers: async () => [{
      id: "unlinked-student",
      username: "unlinked",
      email: "student@example.test",
      full_name: "Unlinked Student",
      role: "Student",
      school: "MAU Community School",
      status: "Active",
      grade_section: "Grade 8",
      gender: "Female",
      created_at: now,
      updated_at: now,
      proof_reference: null,
      parent_id: null,
      must_change_password: false,
      department: null,
      linked_student_id: null,
      linked_student_username: null,
    }],
    getScores: async () => [{
      student_user_id: "unlinked-student",
      percentage: 42,
      source: "quiz",
    }],
    listParentStudentLinks: async () => [],
  } as unknown as AdminRepository;
  let includeAnswerKey: boolean | undefined;
  const learningRepository = {
    getQuiz: async () => quiz,
    listQuizQuestions: async (_quizId: string, include: boolean) => {
      includeAnswerKey = include;
      return [quizQuestion];
    },
    listQuestions: async () => [{
      id: "bank-question",
      subject: "Mathematics",
      grade: "Grade 8",
      chapter: "Chapter 1",
      chapterAm: "ምዕራፍ 1",
      prompt: "Question?",
      promptAm: "ጥያቄ?",
      options: ["A", "B"],
      optionsAm: ["ሀ", "ለ"],
      correctIndex: 1,
      explanation: "Private solution",
      createdBy: "teacher-id",
      createdAt: now,
      updatedAt: now,
    }],
  } as unknown as LearningRepository;
  const identityProvider = {
    setClaims: async () => {},
    revokeRefreshTokens: async () => {},
  } as unknown as IdentityProvider;
  const mirror = { put: async () => {} } as AdminProfileMirror;
  const passwords = {
    hash: async (value: string) => value,
    compare: async () => false,
  } as PasswordHasher;
  const adminService = new AdminService(
    authRepository,
    adminRepository,
    identityProvider,
    mirror,
    passwords,
    "MAU Community School",
  );
  const learningService = new LearningService(
    authRepository,
    learningRepository,
    adminRepository,
    null,
  );
  const requireIdentity = createRequireIdentity(
    async (token) => {
      if (token === "invalid-token") throw new Error("expired token");
      return { uid: token };
    },
    async (uid) => {
      const profile = profiles.get(uid);
      if (!profile || profile.status !== "Active") {
        throw new HttpError(403, "ACCESS_DENIED", "An active account is required.");
      }
    },
  );
  const rateLimits = new Map<string, number>();
  const rateLimit: (action: string, limit: number, windowSeconds: number) => RequestHandler =
    (action, limit) => {
      rateLimits.set(action, limit);
      return (_req, _res, next) => next();
    };
  const app = express();
  app.use(express.json());
  app.use((_req, res, next) => {
    res.locals.adminService = adminService;
    res.locals.learningService = learningService;
    res.locals.authService = {
      resolveLoginIdentity: async (identifier: string) => ({
        firebaseEmail: `${identifier}@auth.saamep.invalid`,
      }),
    };
    next();
  });
  app.use("/admin", createAdminRouter(rateLimit, requireIdentity));
  app.use("/api/admin", createAdminRouter(rateLimit, requireIdentity));
  app.use("/api/auth", createAuthRouter(rateLimit, requireIdentity));
  app.use("/learning", createLearningRouter(rateLimit, requireIdentity));
  app.use("/api", createLearningRouter(rateLimit, requireIdentity));
  const errorHandler: ErrorRequestHandler = (error, req, res, _next) => {
    const mapped = asHttpError(error);
    const language = selectLanguage(
      req.query.lang,
      req.header("accept-language"),
      res.locals.preferredLanguage,
    );
    res.status(mapped.status).json({
      error: {
        code: mapped.code,
        message: localizeMessage(mapped.code, mapped.message, language),
      },
    });
  };
  app.use(errorHandler);

  return {
    app,
    rateLimits,
    get includeAnswerKey() {
      return includeAnswerKey;
    },
  };
}

async function withServer(
  action: (baseUrl: string, includeAnswerKey: () => boolean | undefined) => Promise<void>,
) {
  const harness = createSecurityApp();
  const server = harness.app.listen(0, "127.0.0.1");
  await new Promise<void>((resolve) => server.once("listening", resolve));
  const address = server.address();
  assert.ok(address && typeof address === "object");
  try {
    await action(
      `http://127.0.0.1:${address.port}`,
      () => harness.includeAnswerKey,
    );
  } finally {
    await new Promise<void>((resolve, reject) => {
      server.close((error) => error ? reject(error) : resolve());
    });
  }
}

test("unauthenticated, Pending, Rejected, and Suspended identities are denied", async () => {
  await withServer(async (baseUrl) => {
    const missing = await fetch(`${baseUrl}/learning/questions`);
    assert.equal(missing.status, 401);

    const invalid = await fetch(`${baseUrl}/learning/questions`, {
      headers: { authorization: "Bearer invalid-token" },
    });
    assert.equal(invalid.status, 401);

    for (const token of ["pending-token", "rejected-token", "suspended-token"]) {
      const response = await fetch(`${baseUrl}/learning/questions`, {
        headers: { authorization: `Bearer ${token}` },
      });
      assert.equal(response.status, 403, token);
    }

    const active = await fetch(`${baseUrl}/learning/questions`, {
      headers: { authorization: `Bearer ${student.firebase_uid}` },
    });
    assert.equal(active.status, 200);
  });
});

test("login and password recovery routes have server-side rate limits", async () => {
  const harness = createSecurityApp();
  assert.equal(harness.rateLimits.get("login"), 10);
  assert.equal(harness.rateLimits.get("recover"), 5);
  const server = harness.app.listen(0, "127.0.0.1");
  await new Promise<void>((resolve) => server.once("listening", resolve));
  const address = server.address();
  assert.ok(address && typeof address === "object");
  try {
    const response = await fetch(
      `http://127.0.0.1:${address.port}/api/auth/login/attempt`,
      {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ identifier: "student.eight" }),
      },
    );
    assert.equal(response.status, 200);
  } finally {
    await new Promise<void>((resolve, reject) => {
      server.close((error) => error ? reject(error) : resolve());
    });
  }
});

test("Student cannot cross into Admin or Teacher write routes", async () => {
  await withServer(async (baseUrl) => {
    const headers = {
      authorization: `Bearer ${student.firebase_uid}`,
      "content-type": "application/json",
    };
    const adminResponse = await fetch(`${baseUrl}/api/admin/users`, {
      headers,
    });
    assert.equal(adminResponse.status, 403);

    const teacherResponse = await fetch(`${baseUrl}/api/teacher/analytics`, {
      headers: { authorization: headers.authorization },
    });
    assert.equal(teacherResponse.status, 403);
  });
});

test("Admin student filters and CSV export use quiz attempt records", async () => {
  await withServer(async (baseUrl) => {
    const headers = { authorization: `Bearer ${admin.firebase_uid}` };
    const filtered = await fetch(
      `${baseUrl}/api/admin/students?section=Grade%208&gender=Female&minScore=40&maxScore=50`,
      { headers },
    );
    assert.equal(filtered.status, 200);
    const students = await filtered.json() as Array<{
      average_score: number;
      quiz_attempts: number;
    }>;
    assert.equal(students.length, 1);
    assert.equal(students[0].average_score, 42);
    assert.equal(students[0].quiz_attempts, 1);

    const csv = await fetch(`${baseUrl}/api/admin/students/export`, { headers });
    assert.equal(csv.status, 200);
    assert.match(csv.headers.get("content-type") ?? "", /text\/csv/);
    assert.match(
      await csv.text(),
      /"unlinked","Unlinked Student","student@example\.test"/,
    );
  });
});

test("Parent cannot read an unlinked student's results", async () => {
  await withServer(async (baseUrl) => {
    const response = await fetch(
      `${baseUrl}/api/parent/children/11111111-1111-4111-8111-111111111111/progress`,
      { headers: { authorization: `Bearer ${parent.firebase_uid}` } },
    );
    assert.equal(response.status, 403);
    const body = await response.json() as { error: { code: string } };
    assert.equal(body.error.code, "PARENT_STUDENT_LINK_REQUIRED");

    const amharicResponse = await fetch(
      `${baseUrl}/api/parent/children/11111111-1111-4111-8111-111111111111/progress`,
      {
        headers: {
          authorization: `Bearer ${parent.firebase_uid}`,
          "accept-language": "am",
        },
      },
    );
    assert.equal(amharicResponse.status, 403);
    const amharicBody = await amharicResponse.json() as {
      error: { code: string; message: string };
    };
    assert.equal(amharicBody.error.code, "PARENT_STUDENT_LINK_REQUIRED");
    assert.match(amharicBody.error.message, /[\u1200-\u137f]/);
    assert.doesNotMatch(amharicBody.error.message, /parent|student|progress/i);
  });
});

test("Parent endpoints remain view-only for attempts and study plans", async () => {
  await withServer(async (baseUrl) => {
    const headers = {
      authorization: `Bearer ${parent.firebase_uid}`,
      "content-type": "application/json",
    };
    const attempt = await fetch(`${baseUrl}/api/quiz-attempts`, {
      method: "POST",
      headers,
      body: JSON.stringify({
        subject: "Mathematics",
        assessment: "Chapter 1 Quiz",
        answers: [{
          questionId: "11111111-1111-4111-8111-111111111111",
          answerIndex: 0,
        }],
      }),
    });
    assert.equal(attempt.status, 403);

    const plan = await fetch(`${baseUrl}/api/teacher/study-plans`, {
      method: "POST",
      headers,
      body: JSON.stringify({
        studentUserId: "11111111-1111-4111-8111-111111111111",
        subject: "Mathematics",
        durationDays: 3,
        weakChapters: ["Chapter 1"],
      }),
    });
    assert.equal(plan.status, 403);
  });
});

test("student quiz review and question bank omit answer keys and hints", async () => {
  await withServer(async (baseUrl, readIncludeAnswerKey) => {
    const headers = { authorization: `Bearer ${student.firebase_uid}` };
    const quizResponse = await fetch(
      `${baseUrl}/api/student/quizzes/${quiz.id}`,
      { headers },
    );
    assert.equal(quizResponse.status, 200);
    const quizBody = await quizResponse.json() as {
      questions: Array<{
        correctAnswer: string | null;
        explanation: string | null;
        questionTextAm?: string | null;
        optionsAm?: string[] | null;
      }>;
    };
    assert.equal(readIncludeAnswerKey(), false);
    assert.equal(quizBody.questions[0].correctAnswer, null);
    assert.equal(quizBody.questions[0].explanation, null);
    assert.equal(
      quizBody.questions[0].questionTextAm,
      "ከቁጥሮቹ ውስጥ ጥንድ የሆነው የትኛው ነው?",
    );
    assert.deepEqual(quizBody.questions[0].optionsAm, ["1", "2", "3", "5"]);

    const bankResponse = await fetch(`${baseUrl}/api/quiz-questions`, {
      headers,
    });
    assert.equal(bankResponse.status, 200);
    const bankBody = await bankResponse.json() as Array<Record<string, unknown>>;
    assert.equal("correctIndex" in bankBody[0], false);
    assert.equal("explanation" in bankBody[0], false);
    assert.equal(bankBody[0].promptAm, "ጥያቄ?");
    assert.deepEqual(bankBody[0].optionsAm, ["ሀ", "ለ"]);
  });
});
