import assert from "node:assert/strict";
import express, { ErrorRequestHandler, RequestHandler } from "express";
import { test } from "node:test";
import { LearningService } from "../src/application/learning-service";
import { createAdminRouter } from "../src/application/http/admin-routes";
import { createLearningRouter } from "../src/application/http/learning-routes";
import { createRequireIdentity } from "../src/application/http/auth-middleware";
import {
  AdminRepository,
  AuthRepository,
  LearningRepository,
} from "../src/application/ports";
import { HttpError, asHttpError } from "../src/domain/errors";
import { localizeMessage, selectLanguage } from "../src/domain/language";
import {
  LearningQuiz,
  OfficialRegionalResult,
  QuizAttempt,
  QuizQuestion,
  RegionalAttemptRecord,
} from "../src/domain/learning-models";
import { UserProfile } from "../src/domain/models";

const now = "2026-01-01T00:00:00.000Z";
const studentId = "00000000-0000-4000-8000-000000000001";
const secondStudentId = "00000000-0000-4000-8000-000000000002";
const parentId = "00000000-0000-4000-8000-000000000003";
const unlinkedParentId = "00000000-0000-4000-8000-000000000004";
const adminId = "00000000-0000-4000-8000-000000000005";
const teacherId = "00000000-0000-4000-8000-000000000006";
const gradeSevenId = "00000000-0000-4000-8000-000000000007";
const regionalQuizId = "00000000-0000-4000-8000-000000000011";
const mockQuizId = "00000000-0000-4000-8000-000000000012";
const questionId = "00000000-0000-4000-8000-000000000021";
const attemptId = "00000000-0000-4000-8000-000000000031";

function user(
  id: string,
  token: string,
  role: UserProfile["role"],
  username: string,
  gradeSection: string | null = null,
): UserProfile {
  return {
    id,
    firebase_uid: token,
    role,
    full_name: username,
    username,
    email: `${username}@example.test`,
    school: "MAU Community School",
    status: "Active",
    grade_section: gradeSection,
    security_question: "Question?",
    security_answer_hash: "hashed-answer",
    created_at: now,
    updated_at: now,
  };
}

function adminUser(profile: UserProfile) {
  return {
    ...profile,
    grade_section: profile.grade_section ?? null,
    gender: null,
    proof_reference: null,
    parent_id: null,
    must_change_password: false,
    department: null,
    linked_student_id: null,
    linked_student_username: null,
  };
}

function setup() {
  const profiles = [
    user(studentId, "student-token", "Student", "student.one", "Grade 8 A"),
    user(secondStudentId, "second-student-token", "Student", "student.two", "Grade 8 B"),
    user(parentId, "parent-token", "Parent", "parent.one"),
    user(unlinkedParentId, "unlinked-parent-token", "Parent", "parent.two"),
    user(adminId, "admin-token", "Admin", "admin.one"),
    user(teacherId, "teacher-token", "Teacher", "teacher.one"),
    user(gradeSevenId, "grade-seven-token", "Student", "student.seven", "Grade 7"),
  ];
  const profilesByToken = new Map(profiles.map((profile) => [profile.firebase_uid, profile]));
  const studentsById = new Map(profiles.map((profile) => [profile.id, profile]));
  const quizzes = new Map<string, LearningQuiz>([
    [regionalQuizId, {
      id: regionalQuizId,
      courseId: "Mathematics",
      subject: "Mathematics",
      teacherId,
      grade: 8,
      examType: "PAST_EXAM",
      examYear: "2018 E.C.",
      examMode: "regional_exam",
      title: "Regional Mathematics 2018",
      chapter: "Regional examination",
      durationMinutes: 60,
      difficulty: "Advanced",
      isPublished: true,
      createdAt: now,
    }],
    [mockQuizId, {
      id: mockQuizId,
      courseId: "Mathematics",
      subject: "Mathematics",
      teacherId,
      grade: 8,
      examType: "CHAPTER_QUIZ",
      examYear: "2018 E.C.",
      examMode: "mock_exam",
      title: "Mock Mathematics 2018",
      chapter: "Regional mock examination",
      durationMinutes: 60,
      difficulty: "Advanced",
      isPublished: true,
      createdAt: now,
    }],
  ]);
  const question: QuizQuestion = {
    id: questionId,
    quizId: regionalQuizId,
    questionText: "One plus one?",
    options: ["1", "2", "3", "4"],
    correctAnswer: "B",
    explanation: "Two.",
  };
  const attempts = new Map<string, QuizAttempt>();
  const official = new Map<string, OfficialRegionalResult>();
  const studyPlans: Array<Record<string, unknown>> = [];
  let mockSubmissions = 0;
  const authRepository = {
    findByFirebaseUid: async (uid: string) => profilesByToken.get(uid) ?? null,
    findById: async (id: string) =>
      profiles.find((profile) => profile.id === id) ?? null,
  } as unknown as AuthRepository;
  const adminRepository = {
    listUsers: async (filter: { role?: UserProfile["role"]; status?: string }) =>
      profiles.filter((profile) =>
        (!filter.role || profile.role === filter.role) &&
        (!filter.status || profile.status === filter.status),
      ).map(adminUser),
    listParentStudentLinks: async () => [{
      id: "parent-link",
      parent_user_id: parentId,
      parent_username: "parent.one",
      parent_full_name: "parent.one",
      student_user_id: studentId,
      student_username: "student.one",
      student_full_name: "student.one",
      status: "Active",
      created_at: now,
      updated_at: now,
    }],
    getSettings: async () => ({
      atRiskThreshold: 50,
      approvalRequired: true,
      sessionCacheMinutes: 60,
    }),
  } as unknown as AdminRepository;
  const learningRepository = {
    getQuiz: async (id: string) => quizzes.get(id) ?? null,
    listQuizQuestions: async (id: string) => [{
      ...question,
      quizId: id,
    }],
    createRegionalExamAttempt: async (ownerId: string, input: {
      quizId: string;
      subject: string;
      assessment: string;
      examYear: string;
      score: number;
      total: number;
      answers: QuizAttempt["answers"];
      review: QuizAttempt["review"];
    }) => {
      const attempt: QuizAttempt = {
        id: attemptId,
        studentUserId: ownerId,
        subject: input.subject,
        assessment: input.assessment,
        score: input.score,
        total: input.total,
        percentage: input.total === 0 ? 0 : input.score * 100 / input.total,
        answers: input.answers,
        review: input.review,
        completedAt: now,
        quizId: input.quizId,
        examType: "PAST_EXAM",
        examYear: input.examYear,
        grade: 8,
        examMode: "regional_exam",
        releaseStatus: "pending_release",
        releasedBy: null,
        releasedAt: null,
      };
      attempts.set(attempt.id, attempt);
      return attempt;
    },
    createLearningQuizResult: async (_ownerId: string, quiz: LearningQuiz) => {
      mockSubmissions += 1;
      return {
        id: "instant-mock-result",
        studentId,
        quizId: quiz.id,
        score: 1,
        totalQuestions: 1,
        percentage: 100,
        submittedAt: now,
        answers: [{ questionId, answer: "B" as const }],
        review: [{
          questionId,
          questionText: question.questionText,
          options: question.options,
          correctAnswer: "B" as const,
          answer: "B" as const,
          explanation: question.explanation,
        }],
        studyPlan: null,
      };
    },
    listQuizAttempts: async (ownerId: string) => [...attempts.values()].filter((attempt) =>
      attempt.studentUserId === ownerId &&
      attempt.examMode !== "regional_exam" &&
      attempt.releaseStatus !== "pending_release",
    ),
    listPendingRegionalAttempts: async (ownerId: string) =>
      [...attempts.values()]
        .filter((attempt) =>
          attempt.studentUserId === ownerId && attempt.releaseStatus === "pending_release",
        )
        .map((attempt) => ({
          id: attempt.id,
          subject: attempt.subject,
          assessment: attempt.assessment,
          examYear: attempt.examYear ?? null,
          completedAt: attempt.completedAt,
        })),
    listRegionalAttemptRecords: async (filter: {
      year?: string;
      subject?: string;
      section?: string;
      releaseStatus?: "pending_release" | "published";
    }) => [...attempts.values()].flatMap((attempt): RegionalAttemptRecord[] => {
      const profile = studentsById.get(attempt.studentUserId);
      if (!profile ||
          (filter.year && filter.year !== attempt.examYear) ||
          (filter.subject && filter.subject !== attempt.subject) ||
          (filter.releaseStatus && filter.releaseStatus !== attempt.releaseStatus) ||
          (filter.section && filter.section.toLowerCase() !== profile.grade_section?.toLowerCase())) {
        return [];
      }
      return [{
        id: attempt.id,
        student_id: profile.id,
        student_username: profile.username,
        roll_no: profile.id === secondStudentId ? "ROLL-8-B" : null,
        status: attempt.score * 2 >= attempt.total ? "Promoted" : "Needs Support",
        section: profile.grade_section ?? "",
        exam_year: attempt.examYear ?? "",
        subject: attempt.subject,
        score: attempt.score,
        total_questions: attempt.total,
        percentage: attempt.percentage,
        release_status: attempt.releaseStatus === "pending_release"
          ? "pending_release"
          : "published",
        completed_at: attempt.completedAt,
        published_at: attempt.publishedAt ?? null,
        published_by_admin_id: attempt.publishedByAdminId ?? null,
        source: "submitted_exam",
      }];
    }),
    publishRegionalAttemptIds: async (ids: string[], releaser: string) => {
      const changed: string[] = [];
      for (const id of ids) {
        const attempt = attempts.get(id);
        if (!attempt || attempt.releaseStatus !== "pending_release") continue;
        const updated = {
          ...attempt,
          releaseStatus: "published" as const,
          publishedByAdminId: releaser,
          publishedAt: now,
          releasedBy: releaser,
          releasedAt: now,
        };
        attempts.set(id, updated);
        const key = `${attempt.studentUserId}:${attempt.examYear}:${attempt.subject}`;
        official.set(key, {
          id: `official-${attempt.id}`,
          student_id: attempt.studentUserId,
          student_username: studentsById.get(attempt.studentUserId)!.username,
          roll_no: attempt.studentUserId === secondStudentId ? "ROLL-8-B" : null,
          status: attempt.score * 2 >= attempt.total ? "Promoted" : "Needs Support",
          section: studentsById.get(attempt.studentUserId)!.grade_section!,
          exam_year: attempt.examYear!,
          subject: attempt.subject,
          score: attempt.score,
          total_questions: attempt.total,
          percentage: attempt.percentage,
          release_status: "published",
          published_at: now,
          published_by_admin_id: releaser,
          source: "submitted_exam",
        });
        changed.push(id);
      }
      return changed;
    },
    upsertOfficialRegionalResults: async (rows: Array<{
      student_username?: string;
      roll_no?: string;
      exam_year: string;
      subject: string;
      score: number;
      total_questions: number;
      studentId: string;
      studentUsername: string;
      rollNo: string | null;
      publishedByAdminId: string;
    }>) => {
      for (const row of rows) {
        const profile = studentsById.get(row.studentId)!;
        const key = `${row.studentId}:${row.exam_year}:${row.subject}`;
        official.set(key, {
          id: `official-${key}`,
          student_id: row.studentId,
          student_username: row.studentUsername,
          roll_no: row.rollNo,
          status: row.score * 2 >= row.total_questions ? "Promoted" : "Needs Support",
          section: profile.grade_section!,
          exam_year: row.exam_year,
          subject: row.subject,
          score: row.score,
          total_questions: row.total_questions,
          percentage: row.score * 100 / row.total_questions,
          release_status: "published",
          published_at: now,
          published_by_admin_id: row.publishedByAdminId,
          source: "admin_upload",
        });
      }
      return rows.map((row) => ({
        studentId: row.studentId,
        examYear: row.exam_year,
        subject: row.subject,
      }));
    },
    listOfficialRegionalResults: async (ownerId?: string) =>
      [...official.values()].filter((result) => !ownerId || result.student_id === ownerId),
    resolveRegionalStudent: async (identifier: string) => {
      const profile = profiles.find((candidate) =>
        candidate.role === "Student" &&
        (candidate.username === identifier.toLowerCase() ||
          (candidate.id === secondStudentId && identifier === "ROLL-8-B")),
      );
      return profile ? {
        id: profile.id,
        username: profile.username,
        fullName: profile.full_name,
        school: profile.school,
        gradeSection: profile.grade_section ?? null,
        rollNo: profile.id === secondStudentId ? "ROLL-8-B" : null,
      } : null;
    },
    listStudentChapterPerformance: async () => [],
    createStudyPlan: async (authorId: string, input: {
      studentUserId: string;
      subject: string;
      durationDays: 3 | 7;
      weakChapters: string[];
      triggerScore?: number;
      triggerAssessment?: string;
    }) => {
      const plan = {
        id: `study-plan-${studyPlans.length + 1}`,
        studentUserId: input.studentUserId,
        subject: input.subject,
        grade: 8,
        durationDays: input.durationDays,
        weakChapters: input.weakChapters,
        completedDays: [],
        attachedQuizIds: [],
        assignedBy: authorId,
        triggerScore: input.triggerScore ?? null,
        triggerAssessment: input.triggerAssessment ?? null,
      };
      studyPlans.push(plan);
      return plan;
    },
    listStudyPlans: async (ownerId: string) =>
      studyPlans.filter((plan) => plan.studentUserId === ownerId),
    listMaterials: async () => [],
    listVideos: async () => [],
  } as unknown as LearningRepository;

  const learningService = new LearningService(
    authRepository,
    learningRepository,
    adminRepository,
    null,
  );
  const identity = createRequireIdentity(async (token) => ({ uid: token }));
  const rateLimit: (action: string, limit: number, windowSeconds: number) => RequestHandler =
    () => (_req, _res, next) => next();
  const app = express();
  app.use(express.text({ type: ["text/csv", "application/csv"], limit: "1mb" }));
  app.use(express.json());
  app.use((req, res, next) => {
    res.locals.learningService = learningService;
    res.locals.preferredLanguage = "en";
    next();
  });
  app.use("/api", createLearningRouter(rateLimit, identity));
  app.use("/api/admin", createAdminRouter(rateLimit, identity));
  const errorHandler: ErrorRequestHandler = (error, req, res, _next) => {
    const mapped = asHttpError(error);
    const language = selectLanguage(req.query.lang, req.header("accept-language"));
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
    mockSubmissionCount: () => mockSubmissions,
    studyPlanCount: (ownerId: string) =>
      studyPlans.filter((plan) => plan.studentUserId === ownerId).length,
  };
}

async function withServer(action: (baseUrl: string, harness: ReturnType<typeof setup>) => Promise<void>) {
  const harness = setup();
  const server = harness.app.listen(0, "127.0.0.1");
  await new Promise<void>((resolve) => server.once("listening", resolve));
  const address = server.address();
  assert.ok(address && typeof address === "object");
  try {
    await action(`http://127.0.0.1:${address.port}`, harness);
  } finally {
    await new Promise<void>((resolve, reject) => {
      server.close((error) => error ? reject(error) : resolve());
    });
  }
}

test("regional submissions are sealed, hidden from analytics and parent progress, and privately published", async () => {
  const previousPin = process.env.SAAMEP_EXAM_PIN_MATH_2018;
  process.env.SAAMEP_EXAM_PIN_MATH_2018 = "secure-pin";
  try {
    await withServer(async (baseUrl, harness) => {
      const headers = {
        authorization: "Bearer student-token",
        "content-type": "application/json",
      };
      const unlocked = await fetch(`${baseUrl}/api/student/exams/${regionalQuizId}/unlock`, {
        method: "POST",
        headers,
        body: JSON.stringify({ ethicsCertified: true, pin: "secure-pin" }),
      });
      assert.equal(unlocked.status, 200);
      const session = await unlocked.json() as { sessionToken: string };
      const submitted = await fetch(
        `${baseUrl}/api/student/exams/${regionalQuizId}/submit?lang=am`,
        {
          method: "POST",
          headers,
          body: JSON.stringify({
            sessionToken: session.sessionToken,
            answers: [{ questionId, answer: "A" }],
          }),
        },
      );
      assert.equal(submitted.status, 201);
      const sealed = await submitted.json() as Record<string, unknown>;
      assert.equal(sealed.submitted, true);
      assert.equal(sealed.sealed, true);
      assert.equal(sealed.status, "pending_release");
      assert.equal(typeof sealed.message, "string");
      assert.match(String(sealed.message), /ውጤት/);
      assert.deepEqual(Object.keys(sealed).sort(), ["message", "sealed", "status", "submitted"]);
      assert.equal(JSON.stringify(sealed).includes("score"), false);
      assert.equal(JSON.stringify(sealed).includes("correctAnswer"), false);

      const attempts = await fetch(`${baseUrl}/api/quiz-attempts`, { headers });
      assert.equal(attempts.status, 200);
      assert.deepEqual(await attempts.json(), []);
      const analytics = await fetch(`${baseUrl}/api/student/analytics`, { headers });
      assert.equal(analytics.status, 200);
      assert.equal((await analytics.json() as { totalAttempts: number }).totalAttempts, 0);
      const resultsResponse = await fetch(`${baseUrl}/api/student/results`, { headers });
      assert.equal(resultsResponse.status, 200);
      const results = await resultsResponse.json() as {
        publishedResults: unknown[];
        pendingCount: number;
        pendingResults: Array<Record<string, unknown>>;
      };
      assert.equal(results.pendingCount, 1);
      assert.equal(results.publishedResults.length, 0);
      assert.equal(results.pendingResults.length, 1);
      assert.equal(results.pendingResults[0].release_status, "pending_release");
      assert.equal("score" in results.pendingResults[0], false);
      assert.equal("answers" in results.pendingResults[0], false);
      assert.equal(harness.studyPlanCount(studentId), 0);

      const parentHeaders = { authorization: "Bearer parent-token" };

      for (const token of ["student-token", "teacher-token", "parent-token"]) {
        const denied = await fetch(`${baseUrl}/api/admin/regional-results`, {
          headers: { authorization: `Bearer ${token}` },
        });
        assert.equal(denied.status, 403);
        const deniedPublish = await fetch(`${baseUrl}/api/admin/regional-results/publish`, {
          method: "POST",
          headers: { ...headers, authorization: `Bearer ${token}` },
          body: JSON.stringify({ attemptIds: [attemptId] }),
        });
        assert.equal(deniedPublish.status, 403);
        const deniedUpload = await fetch(`${baseUrl}/api/admin/regional-results/upload`, {
          method: "POST",
          headers: { ...headers, authorization: `Bearer ${token}` },
          body: JSON.stringify({
            username: "student.one",
            year: "2015 E.C.",
            subject: "Mathematics",
            score: 9,
            total_questions: 10,
          }),
        });
        assert.equal(deniedUpload.status, 403);
      }

      const pendingAdminRows = await fetch(
        `${baseUrl}/api/admin/regional-results?year=2018%20E.C.&subject=Mathematics&section=Grade%208%20A&release_status=pending_release`,
        { headers: { authorization: "Bearer admin-token" } },
      );
      assert.equal(pendingAdminRows.status, 200);
      const pendingAdminData = await pendingAdminRows.json() as Array<Record<string, unknown>>;
      assert.equal(pendingAdminData.length, 1);
      assert.equal(pendingAdminData[0].release_status, "pending_release");
      assert.equal(pendingAdminData[0].student_id, studentId);
      assert.equal(pendingAdminData[0].student_username, "student.one");
      assert.equal(pendingAdminData[0].source, "submitted_exam");

      const published = await fetch(`${baseUrl}/api/admin/regional-results/publish`, {
        method: "POST",
        headers: { ...headers, authorization: "Bearer admin-token" },
        body: JSON.stringify({ attemptIds: [attemptId] }),
      });
      assert.equal(published.status, 200);
      const publishResponse = await published.json() as {
        published: number;
        release_status: string;
      };
      assert.equal(publishResponse.published, 1);
      assert.equal(publishResponse.release_status, "published");
      assert.equal(harness.studyPlanCount(studentId), 1);
      const adminRows = await fetch(
        `${baseUrl}/api/admin/regional-results?exam_year=2018%20E.C.&subject=Mathematics&section=Grade%208%20A&release_status=published`,
        { headers: { authorization: "Bearer admin-token" } },
      );
      assert.equal(adminRows.status, 200, await adminRows.clone().text());
      const adminRecords = await adminRows.json() as Array<Record<string, unknown>>;
      assert.equal(adminRecords.length, 1);
      assert.equal(adminRecords[0].release_status, "published");
      assert.equal(adminRecords[0].source, "submitted_exam");
      assert.equal(adminRecords[0].published_by_admin_id, adminId);
      const ownerResults = await fetch(`${baseUrl}/api/student/results`, { headers });
      const ownerData = await ownerResults.json() as {
        publishedResults: Array<{
          score: number;
          student_id: string;
          release_status: string;
          status: string;
          published_at: string;
          published_by_admin_id: string;
          source: string;
        }>;
        pendingCount: number;
      };
      assert.equal(ownerData.pendingCount, 0);
      assert.equal(ownerData.publishedResults.length, 1);
      assert.equal(ownerData.publishedResults[0].student_id, studentId);
      assert.equal(ownerData.publishedResults[0].score, 0);
      assert.equal(ownerData.publishedResults[0].release_status, "published");
      assert.equal(ownerData.publishedResults[0].status, "Needs Support");
      assert.equal(ownerData.publishedResults[0].published_at, now);
      assert.equal(ownerData.publishedResults[0].published_by_admin_id, adminId);
      assert.equal(ownerData.publishedResults[0].source, "submitted_exam");
      assert.deepEqual(
        Object.keys(ownerData.publishedResultsByExamYear),
        ["2018 E.C."],
      );
      assert.equal(ownerData.publishedResultsByExamYear["2018 E.C."].length, 1);
      const publishedAnalytics = await fetch(`${baseUrl}/api/student/analytics`, { headers });
      assert.equal(publishedAnalytics.status, 200);
      assert.equal((await publishedAnalytics.json() as { totalAttempts: number }).totalAttempts, 1);
      const otherResults = await fetch(`${baseUrl}/api/student/results`, {
        headers: { ...headers, authorization: "Bearer second-student-token" },
      });
      assert.equal(
        (await otherResults.json() as { publishedResults: unknown[] }).publishedResults.length,
        0,
      );
      const linkedParentResults = await fetch(
        `${baseUrl}/api/parent/children/${studentId}/results`,
        { headers: parentHeaders },
      );
      assert.equal(linkedParentResults.status, 200);
      assert.equal((await linkedParentResults.json() as unknown[]).length, 1);
      const unrelatedParentResults = await fetch(
        `${baseUrl}/api/parent/children/${studentId}/results`,
        { headers: { authorization: "Bearer unlinked-parent-token" } },
      );
      assert.equal(unrelatedParentResults.status, 403);
      const progress = await fetch(
        `${baseUrl}/api/parent/children/${studentId}/progress`,
        { headers: parentHeaders },
      );
      assert.equal(progress.status, 200);
      assert.equal((await progress.json() as { attempts: unknown[] }).attempts.length, 1);
    });
  } finally {
    if (previousPin === undefined) delete process.env.SAAMEP_EXAM_PIN_MATH_2018;
    else process.env.SAAMEP_EXAM_PIN_MATH_2018 = previousPin;
  }
});

test("admin JSON/CSV imports publish eligible Grade 8 results and mock submissions remain instant", async () => {
  await withServer(async (baseUrl, harness) => {
    const studentHeaders = {
      authorization: "Bearer student-token",
      "content-type": "application/json",
    };
    const unlocked = await fetch(`${baseUrl}/api/student/exams/${mockQuizId}/unlock`, {
      method: "POST",
      headers: studentHeaders,
      body: JSON.stringify({}),
    });
    assert.equal(unlocked.status, 200);
    const session = await unlocked.json() as { sessionToken: string };
    const mock = await fetch(`${baseUrl}/api/student/exams/${mockQuizId}/submit`, {
      method: "POST",
      headers: studentHeaders,
      body: JSON.stringify({
        sessionToken: session.sessionToken,
        answers: [{ questionId, answer: "B" }],
      }),
    });
    assert.equal(mock.status, 201);
    const instant = await mock.json() as Record<string, unknown>;
    assert.equal(instant.score, 1);
    assert.equal(instant.percentage, 100);
    assert.equal(harness.mockSubmissionCount(), 1);

    const csv = await fetch(`${baseUrl}/api/admin/regional-results/upload`, {
      method: "POST",
      headers: {
        authorization: "Bearer admin-token",
        "content-type": "text/csv",
      },
      body: "roll_no,exam_year,subject,score,total\r\nROLL-8-B,2019 E.C.,English,17,20\r\n",
    });
    assert.equal(csv.status, 201);
    const csvResponse = await csv.json() as { uploaded: number; release_status: string };
    assert.equal(csvResponse.uploaded, 1);
    assert.equal(csvResponse.release_status, "published");

    const secondStudent = await fetch(`${baseUrl}/api/student/results`, {
      headers: { authorization: "Bearer second-student-token" },
    });
    const result = await secondStudent.json() as {
      publishedResults: Array<{
        exam_year: string;
        subject: string;
        score: number;
        percentage: number;
        student_username: string;
        roll_no: string | null;
        status: string;
        source: string;
      }>;
      publishedResultsByExamYear: Record<string, Array<{ exam_year: string }>>;
    };
    assert.deepEqual(result.publishedResults.map(({ exam_year, subject, score, percentage }) => ({
      exam_year,
      subject,
      score,
      percentage,
      student_username: result.publishedResults[0].student_username,
      roll_no: result.publishedResults[0].roll_no,
      status: result.publishedResults[0].status,
      source: result.publishedResults[0].source,
    })), [{
      exam_year: "2019 E.C.",
      subject: "English",
      score: 17,
      percentage: 85,
      student_username: "student.two",
      roll_no: "ROLL-8-B",
      status: "Promoted",
      source: "admin_upload",
    }]);
    assert.deepEqual(Object.keys(result.publishedResultsByExamYear), ["2019 E.C."]);
    assert.equal(result.publishedResultsByExamYear["2019 E.C."].length, 1);
    const jsonUpload = await fetch(`${baseUrl}/api/admin/regional-results/upload`, {
      method: "POST",
      headers: {
        authorization: "Bearer admin-token",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        student_username: "student.one",
        exam_year: "2015 E.C.",
        subject: "Mathematics",
        score: 4,
        total_questions: 10,
      }),
    });
    assert.equal(jsonUpload.status, 201);
    const jsonUploadResponse = await jsonUpload.json() as {
      uploaded: number;
      release_status: string;
    };
    assert.equal(jsonUploadResponse.uploaded, 1);
    assert.equal(jsonUploadResponse.release_status, "published");
    assert.equal(harness.studyPlanCount(studentId), 1);
    const duplicateUpload = await fetch(`${baseUrl}/api/admin/regional-results/upload`, {
      method: "POST",
      headers: {
        authorization: "Bearer admin-token",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        student_username: "student.one",
        exam_year: "2015 E.C.",
        subject: "Mathematics",
        score: 4,
        total_questions: 10,
      }),
    });
    assert.equal(duplicateUpload.status, 201);
    assert.equal(harness.studyPlanCount(studentId), 1);
    const privateOtherStudent = await fetch(`${baseUrl}/api/student/results`, {
      headers: { authorization: "Bearer student-token" },
    });
    assert.equal(privateOtherStudent.status, 200);
    const privateOtherData = await privateOtherStudent.json() as {
      publishedResults: Array<{ exam_year: string; subject: string }>;
      publishedResultsByExamYear: Record<string, Array<{ exam_year: string }>>;
    };
    assert.deepEqual(
      privateOtherData.publishedResults.map(({ exam_year, subject }) => ({ exam_year, subject })),
      [{ exam_year: "2015 E.C.", subject: "Mathematics" }],
    );
    assert.deepEqual(Object.keys(privateOtherData.publishedResultsByExamYear), ["2015 E.C."]);
    const uploadedAnalytics = await fetch(`${baseUrl}/api/student/analytics`, {
      headers: { authorization: "Bearer student-token" },
    });
    assert.equal(uploadedAnalytics.status, 200);
    assert.equal((await uploadedAnalytics.json() as { totalAttempts: number }).totalAttempts, 1);

    const forbiddenGrade = await fetch(`${baseUrl}/api/admin/regional-results/upload`, {
      method: "POST",
      headers: {
        authorization: "Bearer admin-token",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        records: [{
          username: "student.seven",
          year: "2019 E.C.",
          subject: "Mathematics",
          score: 2,
          total_questions: 3,
        }],
      }),
    });
    assert.equal(forbiddenGrade.status, 400);
  });
});
