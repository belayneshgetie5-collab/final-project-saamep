import assert from "node:assert/strict";
import { test } from "node:test";
import { AdminService } from "../src/application/admin-service";
import { AuthService } from "../src/application/auth-service";
import { LearningService } from "../src/application/learning-service";
import {
  AdminRepository,
  AdminProfileMirror,
  AuthRepository,
  IdentityProvider,
  LearningRepository,
  PasswordHasher,
  ProfileMirror,
} from "../src/application/ports";
import { HttpError } from "../src/domain/errors";
import {
  AdminUser,
  ParentStudentLink,
  PlatformSettings,
} from "../src/domain/admin-models";
import {
  LearningFilter,
  LearningMaterial,
  LearningMaterialInput,
  LearningQuiz,
  LearningQuizFilter,
  LearningQuizInput,
  LearningQuizResult,
  QuizAttempt,
  QuizQuestion,
  QuizResultAnswer,
  StudyPlan,
  StudyPlanInput,
  TeacherStudentChapterPerformance,
} from "../src/domain/learning-models";
import { AccountStatus, RegistrationInput, UserProfile } from "../src/domain/models";

const school = "MAU Community School";
const timestamp = "2026-01-01T00:00:00.000Z";

function profile(
  id: string,
  uid: string,
  username: string,
  role: UserProfile["role"],
  status: AccountStatus,
  gradeSection: string | null = null,
): UserProfile {
  return {
    id,
    firebase_uid: uid,
    role,
    full_name: username,
    username,
    school,
    status,
    security_question: "First school?",
    security_answer_hash: "hashed-answer",
    created_at: timestamp,
    updated_at: timestamp,
    grade_section: gradeSection,
  };
}

function toAdminUser(user: UserProfile): AdminUser {
  return {
    id: user.id,
    username: user.username,
    full_name: user.full_name,
    role: user.role,
    status: user.status,
    school: user.school,
    created_at: user.created_at,
    updated_at: user.updated_at,
    grade_section: user.grade_section ?? null,
    gender: null,
    must_change_password: false,
    department: null,
    linked_student_id: null,
    linked_student_username: null,
  };
}

test("registered and approved roles share published content, results, and parent progress", async () => {
  const users = new Map<string, UserProfile>([
    ["admin-id", profile("admin-id", "admin-uid", "mau_admin", "Admin", "Active")],
    ["teacher-id", profile("teacher-id", "teacher-uid", "mau_teacher", "Teacher", "Active")],
  ]);
  const registrations = new Map<string, {
    request_fingerprint: string;
    firebase_uid: string;
    response: {
      registrationId: string;
      username: string;
      role: "Student" | "Parent";
      status: "Pending" | "Active";
      school: string;
    };
  }>();
  const links: ParentStudentLink[] = [];
  const verificationEvents: string[] = [];
  const materials: LearningMaterial[] = [];
  const quizzes: LearningQuiz[] = [];
  const quizQuestions = new Map<string, QuizQuestion[]>();
  const quizResults = new Map<string, LearningQuizResult[]>();
  const studyPlans = new Map<string, StudyPlan[]>();
  let nextId = 0;
  const activeSettings: PlatformSettings = {
    atRiskThreshold: 50,
    approvalRequired: true,
    sessionCacheMinutes: 1440,
  };

  const authRepository = {
    findRegistration: async (key: string) => registrations.get(key) ?? null,
    completeRegistration: async (command: {
      idempotencyKey: string;
      requestFingerprint: string;
      firebaseUid: string;
      input: RegistrationInput;
      securityAnswerHash: string;
    }) => {
      const id = `user-${++nextId}`;
      const user = profile(
        id,
        command.firebaseUid,
        command.input.username,
        command.input.role,
        "Pending",
        command.input.gradeSection ?? null,
      );
      users.set(id, { ...user, full_name: command.input.fullName });
      const response = {
        registrationId: command.idempotencyKey,
        username: command.input.username,
        role: command.input.role,
        status: "Pending" as const,
        school,
      };
      registrations.set(command.idempotencyKey, {
        request_fingerprint: command.requestFingerprint,
        firebase_uid: command.firebaseUid,
        response,
      });
      return response;
    },
    findByUsername: async (username: string) =>
      [...users.values()].find((item) => item.username === username) ?? null,
    findStudentByUsername: async (username: string) => {
      const user = [...users.values()].find(
        (item) => item.username === username && item.role === "Student",
      );
      return user
        ? {
            id: user.id,
            username: user.username,
            role: user.role,
            school: user.school,
            status: user.status,
          }
        : null;
    },
    findByFirebaseUid: async (uid: string) =>
      [...users.values()].find((item) => item.firebase_uid === uid) ?? null,
    findById: async (id: string) => users.get(id) ?? null,
    updateUserStatus: async (id: string, status: AccountStatus) => {
      const existing = users.get(id);
      assert.ok(existing);
      const updated = { ...existing, status, updated_at: timestamp };
      users.set(id, updated);
      return updated;
    },
    restoreUserStatus: async () => true,
    updateLinkStatus: async (id: string, status: AccountStatus) => {
      const index = links.findIndex((item) => item.id === id);
      assert.notEqual(index, -1);
      links[index] = { ...links[index], status };
      return { id, status };
    },
  } as unknown as AuthRepository;

  const adminRepository = {
    listUsers: async (filter: { role?: UserProfile["role"]; status?: AccountStatus }) =>
      [...users.values()]
        .filter((user) =>
          (!filter.role || user.role === filter.role) &&
          (!filter.status || user.status === filter.status),
        )
        .map(toAdminUser),
    updateUserProfile: async (id: string, changes: { fullName: string; gradeSection?: string | null }) => {
      const existing = users.get(id);
      assert.ok(existing);
      const updated = {
        ...existing,
        full_name: changes.fullName,
        grade_section: changes.gradeSection ?? existing.grade_section,
      };
      users.set(id, updated);
      return toAdminUser(updated);
    },
    recordVerificationEvent: async (event: { action: string }) => {
      verificationEvents.push(event.action);
    },
    listParentStudentLinks: async () => links,
    createParentStudentLink: async (parentUserId: string, studentUserId: string) => {
      const parent = users.get(parentUserId);
      const student = users.get(studentUserId);
      assert.ok(parent && student);
      const link: ParentStudentLink = {
        id: `link-${++nextId}`,
        parent_user_id: parent.id,
        parent_username: parent.username,
        parent_full_name: parent.full_name,
        student_user_id: student.id,
        student_username: student.username,
        student_full_name: student.full_name,
        status: "Active",
        created_at: timestamp,
        updated_at: timestamp,
      };
      links.push(link);
      return link;
    },
    getSettings: async () => activeSettings,
  } as unknown as AdminRepository;

  const identity = {
    createUser: async ({ email }: { email: string }) => ({
      uid: `firebase-${email.split("@")[0]}`,
    }),
    deleteUser: async () => {},
    setClaims: async () => {},
    updatePassword: async () => {},
    revokeRefreshTokens: async () => {},
  } as unknown as IdentityProvider;
  const mirror = {
    put: async () => {},
    restoreStatus: async () => {},
    delete: async () => {},
  } as unknown as ProfileMirror & AdminProfileMirror;
  const passwords = {
    hash: async (value: string) => `hashed-${value}`,
    compare: async () => false,
  } as PasswordHasher;

  const authService = new AuthService(
    authRepository,
    identity,
    mirror,
    passwords,
    "integration-test-key",
    school,
    adminRepository,
  );
  const adminService = new AdminService(
    authRepository,
    adminRepository,
    identity,
    mirror,
    passwords,
    school,
  );

  const studentRegistration = await authService.register({
    role: "Student",
    fullName: "Flow Student",
    username: "flow_student",
    email: "flow.student@example.edu",
    password: "student-password",
    school,
    gradeSection: "Grade 8",
    gender: "Female",
    proofReference: "FLOW-STUDENT-ID",
    securityQuestion: "First school?",
    securityAnswer: "MAU",
  }, "student-registration-key");
  const parentRegistration = await authService.register({
    role: "Parent",
    fullName: "Flow Parent",
    username: "flow_parent",
    email: "flow.parent@example.edu",
    password: "parent-password",
    school,
    linkedStudentUsername: "flow_student",
    parentId: "FLOW-PARENT-ID",
    securityQuestion: "First school?",
    securityAnswer: "MAU",
  }, "parent-registration-key");
  assert.equal(studentRegistration.receipt.status, "Pending");
  assert.equal(parentRegistration.receipt.status, "Pending");
  await assert.rejects(
    authService.getActiveProfile("firebase-flow_student"),
    (error: unknown) =>
      error instanceof HttpError && error.code === "pending_approval",
  );
  await assert.rejects(
    authService.getActiveProfile("firebase-flow_parent"),
    (error: unknown) =>
      error instanceof HttpError && error.code === "pending_approval",
  );

  const student = [...users.values()].find((item) => item.username === "flow_student");
  const parent = [...users.values()].find((item) => item.username === "flow_parent");
  assert.ok(student && parent);
  await adminService.setUserStatus("admin-uid", student.id, "Active", "Grade 8 / Section A");
  await adminService.setUserStatus("admin-uid", parent.id, "Active");
  await adminService.createParentStudentLink("admin-uid", parent.id, student.id);
  assert.deepEqual(verificationEvents, ["approved", "approved"]);
  assert.equal((await authService.getActiveProfile("firebase-flow_student")).gradeSection, "Grade 8 / Section A");

  const learningRepository = {
    createMaterial: async (authorId: string, input: LearningMaterialInput) => {
      const material: LearningMaterial = {
        id: `material-${++nextId}`,
        materialId: `material-code-${nextId}`,
        title: input.title,
        type: input.type,
        subject: input.subject,
        grade: input.grade,
        chapter: input.chapter,
        examYear: input.examYear ?? null,
        content: input.content ?? null,
        filePath: null,
        fileUrl: null,
        fileName: null,
        fileSize: null,
        mimeType: null,
        bookCategory: "textbook",
        chapterId: null,
        gradeLevel: 8,
        authorOrSource: "MAU Community School",
        materialType: "textbook",
        fileFormat: "text",
        contentJson: input.contentJson ?? null,
        fileSizeLabel: "Text",
        isPublished: input.isPublished ?? true,
        sourceType: null,
        videoUrl: null,
        createdBy: authorId,
        createdAt: timestamp,
        updatedAt: timestamp,
      };
      materials.push(material);
      return material;
    },
    listMaterials: async (filter: LearningFilter) =>
      materials.filter((material) =>
        (!filter.subject || material.subject === filter.subject) &&
        (!filter.grade || material.grade.toLowerCase() === filter.grade.toLowerCase()),
      ),
    getMaterial: async (id: string) =>
      materials.find((item) => item.id === id || item.materialId === id) ?? null,
    listStudentMaterialProgress: async () => [],
    createQuiz: async (teacherId: string, input: LearningQuizInput) => {
      const quizId = `quiz-${++nextId}`;
      const quiz: LearningQuiz = {
        id: quizId,
        courseId: `grade-${input.grade}-${input.subject.toLowerCase().replace(/\s+/g, "-")}`,
        subject: input.subject,
        teacherId,
        grade: input.grade,
        examType: input.examType ?? "CHAPTER_QUIZ",
        examYear: input.examYear ?? null,
        title: input.title,
        chapter: input.chapter,
        durationMinutes: input.durationMinutes,
        difficulty: input.difficulty ?? "Standard",
        isPublished: input.isPublished,
        createdAt: timestamp,
      };
      quizzes.push(quiz);
      quizQuestions.set(
        quizId,
        (input.questions ?? []).map((question, index) => ({
          id: `question-${index + 1}`,
          quizId,
          questionText: question.questionText,
          options: question.options,
          correctAnswer: question.correctAnswer,
          explanation: question.explanation ?? null,
        })),
      );
      return quiz;
    },
    getQuiz: async (id: string) => quizzes.find((item) => item.id === id) ?? null,
    listQuizzes: async (
      filter: LearningQuizFilter,
      _teacherId?: string,
      publishedOnly?: boolean,
    ) => quizzes.filter((quiz) =>
      (filter.grade === undefined || quiz.grade === filter.grade) &&
      (!filter.subject || quiz.subject === filter.subject) &&
      (!filter.examType || quiz.examType === filter.examType) &&
      (!publishedOnly || quiz.isPublished),
    ),
    listQuizQuestions: async (quizId: string, includeAnswerKey: boolean) =>
      (quizQuestions.get(quizId) ?? []).map((question) =>
        includeAnswerKey ? question : { ...question, correctAnswer: undefined },
      ),
    createLearningQuizResult: async (
      studentId: string,
      quiz: LearningQuiz,
      answers: QuizResultAnswer[],
      questions: QuizQuestion[],
    ) => {
      const score = questions.filter((question) =>
        answers.find((answer) => answer.questionId === question.id)?.answer ===
        question.correctAnswer,
      ).length;
      const result: LearningQuizResult = {
        id: `result-${++nextId}`,
        studentId,
        quizId: quiz.id,
        score,
        totalQuestions: questions.length,
        percentage: Math.round(score / questions.length * 100),
        submittedAt: timestamp,
        answers,
        review: questions.map((question) => ({
          questionId: question.id,
          questionText: question.questionText,
          options: question.options,
          correctAnswer: question.correctAnswer,
          answer: answers.find((answer) => answer.questionId === question.id)?.answer ?? null,
          explanation: question.explanation,
        })),
        studyPlan: null,
      };
      quizResults.set(studentId, [...(quizResults.get(studentId) ?? []), result]);
      return result;
    },
    createStudyPlan: async (authorId: string, input: StudyPlanInput) => {
      const plan: StudyPlan = {
        id: `plan-${++nextId}`,
        studentUserId: input.studentUserId,
        teacherId: input.teacherId ?? null,
        courseId: `grade-${input.grade}-${input.subject.toLowerCase().replace(/\s+/g, "-")}`,
        grade: input.grade ?? 8,
        subject: input.subject,
        durationDays: input.durationDays,
        weakChapters: input.weakChapters,
        weakTopic: input.weakTopic ?? input.weakChapters.join(", "),
        days: Array.from({ length: input.durationDays }, (_, index) => ({
          day: index + 1,
          chapter: input.weakChapters[index % input.weakChapters.length],
          focus: "Review and practice",
          tasks: ["Review the chapter", "Try practice questions"],
          completed: false,
        })),
        attachedMaterialIds: input.attachedMaterialIds ?? [],
        attachedVideoIds: input.attachedVideoIds ?? [],
        attachedQuizIds: input.attachedQuizIds ?? [],
        completedDays: [],
        assignedBy: authorId,
        createdAt: timestamp,
      };
      studyPlans.set(input.studentUserId, [
        ...(studyPlans.get(input.studentUserId) ?? []),
        plan,
      ]);
      return plan;
    },
    listStudyPlans: async (studentId: string) => studyPlans.get(studentId) ?? [],
    getStudyPlan: async (planId: string) =>
      [...studyPlans.values()].flat().find((plan) => plan.id === planId) ?? null,
    updateStudyPlanProgress: async (
      studentId: string,
      planId: string,
      input: { completedDays: number[] },
    ) => {
      const plans = studyPlans.get(studentId) ?? [];
      const index = plans.findIndex((plan) => plan.id === planId);
      assert.notEqual(index, -1);
      const plan = {
        ...plans[index],
        completedDays: input.completedDays,
        days: plans[index].days.map((day) => ({
          ...day,
          completed: input.completedDays.includes(day.day),
        })),
      };
      plans[index] = plan;
      studyPlans.set(studentId, plans);
      return plan;
    },
    listQuizAttempts: async (studentId: string): Promise<QuizAttempt[]> =>
      (quizResults.get(studentId) ?? []).map((result) => {
        const quiz = quizzes.find((item) => item.id === result.quizId)!;
        return {
          id: result.id,
          studentUserId: studentId,
          subject: quiz.subject,
          assessment: quiz.title,
          score: result.score,
          total: result.totalQuestions,
          percentage: result.percentage,
          answers: result.answers.map((answer) => ({
            questionId: answer.questionId,
            answerIndex: answer.answer ? "ABCD".indexOf(answer.answer) : -1,
          })),
          review: result.review.map((item) => ({
            questionId: item.questionId,
            subject: quiz.subject,
            chapter: quiz.chapter,
            prompt: item.questionText,
            options: item.options,
            correctIndex: "ABCD".indexOf(item.correctAnswer),
            answerIndex: item.answer ? "ABCD".indexOf(item.answer) : -1,
            explanation: item.explanation,
          })),
          completedAt: result.submittedAt,
          quizId: quiz.id,
          chapter: quiz.chapter,
          examType: quiz.examType,
          grade: quiz.grade,
        };
      }),
    listOfficialRegionalResults: async () => [],
    listStudentChapterPerformance: async (
      studentId: string,
    ): Promise<TeacherStudentChapterPerformance[]> =>
      (quizResults.get(studentId) ?? []).map((result) => {
        const quiz = quizzes.find((item) => item.id === result.quizId)!;
        return {
          subject: quiz.subject,
          chapter: quiz.chapter,
          score: result.score,
          percentage: result.percentage,
          masteryLevel: result.percentage < 50
            ? "At-Risk"
            : result.percentage < 80
            ? "Good"
            : "Excellent",
          attempts: 1,
          lastAttemptAt: result.submittedAt,
          examType: quiz.examType,
        };
      }),
    listVideos: async () => [],
  } as unknown as LearningRepository;

  const learningService = new LearningService(
    authRepository,
    learningRepository,
    adminRepository,
    null,
  );

  await learningService.createMaterial("teacher-uid", {
    title: "Grade 8 Number Systems",
    type: "Textbook",
    subject: "Mathematics",
    grade: "Grade 8",
    chapter: "Chapter 1",
    content: "Whole numbers, integers, and fractions.",
    materialType: "textbook",
    fileFormat: "text",
    contentJson: {
      chapters: [{
        title: "Chapter 1",
        sections: [{
          title: "Whole numbers",
          explanation: "Whole numbers include zero and positive counting numbers.",
          examples: ["0, 1, 2, 3"],
        }],
      }],
    },
    isPublished: true,
  });
  const publishedQuiz = await learningService.createLearningQuiz("teacher-uid", {
    subject: "Mathematics",
    grade: 8,
    title: "Number Systems Check",
    chapter: "Chapter 1",
    durationMinutes: 10,
    isPublished: true,
    questions: [{
      questionText: "Which value is a whole number?",
      options: ["1/2", "3", "2/5", "1/3"],
      correctAnswer: "B",
      explanation: "Three is a whole number.",
    }],
  });

  assert.equal((await learningService.listMaterials("firebase-flow_student", {})).length, 1);
  assert.equal((await learningService.listStudentBooks(
    "firebase-flow_student",
    "Mathematics",
    {},
  )).length, 1);
  assert.equal((await learningService.listQuizzes(
    "firebase-flow_student",
    { grade: 8 },
  )).length, 1);
  await assert.rejects(
    learningService.listMaterials("firebase-flow_student", { grade: "Grade 9" }),
    (error: unknown) =>
      error instanceof HttpError && error.code === "GRADE_ACCESS_DENIED",
  );
  const quizDetails = await learningService.listLearningQuizQuestions(
    "firebase-flow_student",
    publishedQuiz.id,
  );
  assert.equal(quizDetails.questions.length, 1);

  const result = await learningService.submitLearningQuiz(
    "firebase-flow_student",
    publishedQuiz.id,
    [{ questionId: "question-1", answer: "A" }],
  );
  assert.equal(result.percentage, 0);
  assert.equal(result.studyPlan?.durationDays, 7);

  const teacherAnalytics = await learningService.getTeacherAnalytics(
    "teacher-uid",
    { grade: 8, subject: "Mathematics" },
  );
  assert.equal(teacherAnalytics.atRiskStudents[0].studentUserId, student.id);
  assert.equal(teacherAnalytics.atRiskStudents[0].percentage, 0);
  assert.equal(teacherAnalytics.atRiskStudents[0].studyPlanExists, true);

  const parentChildren = await learningService.getParentChildren("firebase-flow_parent");
  assert.equal(parentChildren.children[0].studentId, student.id);
  assert.equal(parentChildren.children[0].atRiskCount, 1);
  const planId = result.studyPlan!.id;
  await learningService.updateStudyPlanProgress(
    "firebase-flow_student",
    planId,
    [1],
  );
  const parentProgress = await learningService.getParentChildProgress(
    "firebase-flow_parent",
    student.id,
  );
  assert.equal(parentProgress.attempts[0].percentage, 0);
  assert.deepEqual(parentProgress.studyPlans[0].completedDays, [1]);

  const retake = await learningService.submitLearningQuiz(
    "firebase-flow_student",
    publishedQuiz.id,
    [{ questionId: "question-1", answer: "B" }],
  );
  assert.equal(retake.percentage, 100);
  const completedParentProgress = await learningService.getParentChildProgress(
    "firebase-flow_parent",
    student.id,
  );
  assert.deepEqual(
    completedParentProgress.studyPlans[0].completedDays,
    [1, 2, 3, 4, 5, 6, 7],
  );

  const unlinkedParent = await authService.register({
    role: "Parent",
    fullName: "Unlinked Parent",
    username: "flow_unlinked_parent",
    email: "unlinked.parent@example.edu",
    password: "parent-password",
    school,
    linkedStudentUsername: "flow_student",
    parentId: "UNLINKED-PARENT-ID",
    securityQuestion: "First school?",
    securityAnswer: "MAU",
  }, "unlinked-parent-key");
  const unlinkedUser = [...users.values()].find(
    (item) => item.username === unlinkedParent.receipt.username,
  );
  assert.ok(unlinkedUser);
  await adminService.setUserStatus("admin-uid", unlinkedUser.id, "Active");
  await assert.rejects(
    learningService.getParentChildProgress(
      "firebase-flow_unlinked_parent",
      student.id,
    ),
    (error: unknown) =>
      error instanceof HttpError &&
      error.status === 403 &&
      error.code === "PARENT_STUDENT_LINK_REQUIRED",
  );
});
