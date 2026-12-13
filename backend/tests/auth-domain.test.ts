import assert from "node:assert/strict";
import { test } from "node:test";
import {
  assertActiveAdmin,
  assertConfiguredSchool,
  assertPublicRole,
  assertValidStudentLink,
  requireActive,
} from "../src/domain/policies";
import {
  AccountStatus,
  ROLES,
  RegistrationInput,
  RegistrationRecord,
  Role,
  UserProfile,
} from "../src/domain/models";
import {
  adminPasswordResetSchema,
  adminUserUpdateSchema,
  approvalSchema,
  parseIdempotencyKey,
  registerSchema,
  parentProfileUpdateSchema,
  parentSecurityQuestionSchema,
  teacherProfileUpdateSchema,
  teacherSecurityQuestionSchema,
} from "../src/domain/validation";
import { AuthService } from "../src/application/auth-service";
import {
  AdminRepository,
  AuthRepository,
  IdentityProvider,
  PasswordHasher,
  ProfileMirror,
} from "../src/application/ports";
import { BcryptPasswordHasher } from "../src/infrastructure/passwords";

test("profile gate denies Pending and Suspended and accepts only Active", () => {
  assert.throws(() => requireActive("Pending"), {
    code: "pending_approval",
    message: "Your account is pending Admin approval.",
  });
  assert.throws(() => requireActive("Suspended"), { code: "account_suspended" });
  assert.throws(() => requireActive("Blocked"), { code: "account_suspended" });
  assert.throws(() => requireActive("Rejected"), { code: "account_suspended" });
  assert.doesNotThrow(() => requireActive("Active"));
});

test("approval endpoint schema accepts Active/Suspended and normalizes legacy Blocked", () => {
  assert.equal(approvalSchema.safeParse({ approvalStatus: "Active" }).success, true);
  assert.equal(approvalSchema.parse({ approvalStatus: "Suspended" }).approvalStatus, "Suspended");
  assert.equal(approvalSchema.parse({ approvalStatus: "Blocked" }).approvalStatus, "Suspended");
  assert.equal(approvalSchema.parse({ approvalStatus: "Rejected" }).approvalStatus, "Rejected");
  assert.equal(approvalSchema.safeParse({ approvalStatus: "Approved" }).success, false);
});

test("admin student grade updates require a valid grade and section", () => {
  const base = { fullName: "Sample Student" };
  assert.equal(
    adminUserUpdateSchema.safeParse({
      ...base,
      gradeSection: "Grade 8 / Section A",
    }).success,
    true,
  );
  assert.equal(
    adminUserUpdateSchema.safeParse({
      ...base,
      gradeSection: "Not a grade",
    }).success,
    false,
  );
});

test("admin password reset enforces the Firebase password policy", () => {
  assert.equal(
    adminPasswordResetSchema.safeParse({ newPassword: "A-long-safe-password-123" }).success,
    true,
  );
  assert.equal(
    adminPasswordResetSchema.safeParse({ newPassword: "short" }).success,
    false,
  );
  assert.equal(
    adminPasswordResetSchema.safeParse({
      newPassword: "A-long-safe-password-123",
      extra: "rejected",
    }).success,
    false,
  );
});

test("teacher profile updates accept only name and supported specialization", () => {
  const valid = {
    fullName: "A Teacher",
    specialization: "Mathematics",
  };
  assert.equal(teacherProfileUpdateSchema.safeParse(valid).success, true);
  assert.equal(
    teacherProfileUpdateSchema.safeParse({
      ...valid,
      role: "Admin",
    }).success,
    false,
  );
  assert.equal(
    teacherProfileUpdateSchema.safeParse({
      ...valid,
      status: "Suspended",
    }).success,
    false,
  );
  assert.equal(
    teacherProfileUpdateSchema.safeParse({
      ...valid,
      specialization: "Unsupported subject",
    }).success,
    false,
  );
});

test("teacher recovery updates require a bounded question and answer", () => {
  assert.equal(
    teacherSecurityQuestionSchema.safeParse({
      securityQuestion: "What was your first school?",
      securityAnswer: "Example answer",
    }).success,
    true,
  );
  assert.equal(
    teacherSecurityQuestionSchema.safeParse({
      securityQuestion: "Question?",
      securityAnswer: "x",
    }).success,
    false,
  );
  assert.equal(
    teacherSecurityQuestionSchema.safeParse({
      securityQuestion: "Question?",
      securityAnswer: "Example answer",
      securityAnswerHash: "plaintext-is-not-accepted",
    }).success,
    false,
  );
});

test("parent profile updates accept only name and relation", () => {
  assert.equal(
    parentProfileUpdateSchema.safeParse({
      fullName: "A Parent",
      relation: "Guardian",
    }).success,
    true,
  );
  assert.equal(
    parentProfileUpdateSchema.safeParse({
      fullName: "A Parent",
      relation: "Guardian",
      role: "Admin",
    }).success,
    false,
  );
  assert.equal(
    parentProfileUpdateSchema.safeParse({
      fullName: "A Parent",
      relation: "Guardian",
      status: "Suspended",
    }).success,
    false,
  );
  assert.equal(
    parentSecurityQuestionSchema.safeParse({
      securityQuestion: "What city were you born in?",
      securityAnswer: "Example answer",
    }).success,
    true,
  );
});

test("teacher profile mutation rejects other roles before repository writes", async () => {
  let updateCalls = 0;
  const student = profile({ firebase_uid: "student-firebase-id" });
  const repository = {
    findByFirebaseUid: async () => student,
    updateTeacherProfile: async () => {
      updateCalls += 1;
      return student;
    },
  } as unknown as AuthRepository;
  const service = new AuthService(
    repository,
    {} as IdentityProvider,
    {} as ProfileMirror,
    { hash: async () => "hash", compare: async () => false },
    "test-key",
    student.school,
  );

  await assert.rejects(
    service.updateTeacherProfile("student-firebase-id", {
      fullName: "Changed name",
      specialization: "Mathematics",
    }),
    { code: "FORBIDDEN" },
  );
  assert.equal(updateCalls, 0);
});

test("parent profile mutation rejects other roles before repository writes", async () => {
  let updateCalls = 0;
  const student = profile({ firebase_uid: "student-firebase-id" });
  const repository = {
    findByFirebaseUid: async () => student,
    updateParentProfile: async () => {
      updateCalls += 1;
      return student;
    },
  } as unknown as AuthRepository;
  const service = new AuthService(
    repository,
    {} as IdentityProvider,
    {} as ProfileMirror,
    { hash: async () => "hash", compare: async () => false },
    "test-key",
    student.school,
  );

  await assert.rejects(
    service.updateParentProfile("student-firebase-id", {
      fullName: "Changed name",
      relation: "Guardian",
    }),
    { code: "FORBIDDEN" },
  );
  assert.equal(updateCalls, 0);
});

test("teacher profile response excludes the recovery answer hash", async () => {
  const teacher = profile({
    firebase_uid: "teacher-firebase-id",
    role: "Teacher",
    specialization: "English",
  });
  const service = new AuthService(
    { findByFirebaseUid: async () => teacher } as unknown as AuthRepository,
    {} as IdentityProvider,
    {} as ProfileMirror,
    { hash: async () => "hash", compare: async () => false },
    "test-key",
    teacher.school,
  );

  const safeProfile = await service.getActiveProfile("teacher-firebase-id");
  assert.equal(safeProfile.specialization, "English");
  assert.equal("security_answer_hash" in safeProfile, false);
  assert.equal("security_question" in safeProfile, false);
});

test("all four roles are represented but public registration remains Student/Parent", () => {
  assert.deepEqual(ROLES, ["Student", "Teacher", "Parent", "Admin"]);
  assert.throws(() => assertPublicRole("Teacher"), { code: "INVALID_ROLE" });
  const base = {
    fullName: "Sample Account",
    username: "sample.account",
    email: "sample@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    securityQuestion: "What was your first school?",
    securityAnswer: "Example answer",
  };
  assert.equal(registerSchema.safeParse({ ...base, role: "Student" }).success, false);
  assert.equal(registerSchema.safeParse({
    ...base,
    role: "Student",
    gradeSection: "Grade 8 / Section A",
    gender: "Female",
    proofReference: "ID-REF-01",
  }).success, true);
  assert.equal(registerSchema.safeParse({ ...base, role: "Student", gradeSection: "Grade 9" }).success, false);
  assert.equal(
    registerSchema.safeParse({
      ...base,
      role: "Parent",
      linkedStudentUsername: "student.one",
      parentId: "PARENT-01",
    }).success,
    true,
  );
  assert.equal(
    registerSchema.safeParse({
      ...base,
      role: "Teacher",
      gradeSection: "Year 1 / A",
    }).success,
    false,
  );
});

test("username schema strips one leading @ and validates normalized length", () => {
  const base = {
    role: "Parent",
    fullName: "Sample Parent",
    email: "parent@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    securityQuestion: "What was your first school?",
    securityAnswer: "Example answer",
  };
  const parsed = registerSchema.safeParse({
    ...base,
    username: "@SeBle",
    linkedStudentUsername: "@Student_01",
    parentId: "PARENT-01",
  });
  assert.equal(parsed.success, true);
  if (parsed.success) {
    assert.equal(parsed.data.username, "seble");
    assert.equal(parsed.data.linkedStudentUsername, "student_01");
  }

  assert.equal(
    registerSchema.safeParse({
      ...base,
      username: `@${"a".repeat(32)}`,
      linkedStudentUsername: "student.one",
      parentId: "PARENT-01",
    }).success,
    true,
  );
  assert.equal(
    registerSchema.safeParse({
      ...base,
      username: `@${"a".repeat(33)}`,
      linkedStudentUsername: "student.one",
      parentId: "PARENT-01",
    }).success,
    false,
  );
  assert.equal(
    registerSchema.safeParse({
      ...base,
      username: "@@seble",
      linkedStudentUsername: "student.one",
      parentId: "PARENT-01",
    }).success,
    false,
  );
});

test("registration key comes from the header and is validated separately from strict JSON", () => {
  assert.equal(parseIdempotencyKey("request-id-0001"), "request-id-0001");
  assert.throws(() => parseIdempotencyKey(undefined), { code: "IDEMPOTENCY_KEY_REQUIRED" });
  assert.throws(() => parseIdempotencyKey("bad key"), { code: "IDEMPOTENCY_KEY_REQUIRED" });
  assert.equal(registerSchema.safeParse({
    role: "Student",
    fullName: "Sample Account",
    username: "sample.account",
    email: "sample@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    gradeSection: "Grade 8 / Section A",
    gender: "Female",
    proofReference: "ID-REF-01",
    securityQuestion: "Question?",
    securityAnswer: "Answer",
    idempotencyKey: "not-a-body-field",
  }).success, false);
});

test("student links require exact username, Student role, and exact configured school", () => {
  const student = {
    id: "student-id",
    username: "student.one",
    role: "Student" as const,
    school: "MAU Community School",
  };
  assert.doesNotThrow(() => assertValidStudentLink(student, "student.one", "MAU Community School"));
  assert.throws(() => assertValidStudentLink(student, "student.other", "MAU Community School"), {
    code: "INVALID_STUDENT_LINK",
  });
  assert.throws(() => assertValidStudentLink({ ...student, role: "Parent" }, "student.one", student.school), {
    code: "INVALID_STUDENT_LINK",
  });
  assert.throws(() => assertConfiguredSchool("mau community school", student.school), {
    code: "SCHOOL_NOT_ALLOWED",
  });
  assert.doesNotThrow(() => assertConfiguredSchool(student.school, student.school));
});

test("administrator authorization requires an Active Admin", () => {
  const admin = profile({ role: "Admin", status: "Active" });
  assert.doesNotThrow(() => assertActiveAdmin(admin));
  assert.throws(() => assertActiveAdmin(profile({ role: "Admin", status: "Pending" })), {
    code: "ADMIN_REQUIRED",
  });
  assert.throws(() => assertActiveAdmin(profile({ role: "Teacher", status: "Active" })), {
    code: "ADMIN_REQUIRED",
  });
});

test("recovery answer verification uses bcrypt and ignores letter case", async () => {
  const hasher = new BcryptPasswordHasher();
  const hash = await hasher.hash("correct horse");
  assert.equal(await hasher.compare("  CORRECT HORSE ", hash), true);
  assert.equal(await hasher.compare("wrong answer", hash), false);
});

test("disabling registration approval does not self-approve student grades", async () => {
  const input: RegistrationInput = {
    role: "Student",
    fullName: "Pending Learner",
    username: "pending.learner",
    email: "pending@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    gradeSection: "Grade 8 / Section A",
    gender: "Female",
    proofReference: "ID-REF-02",
    securityQuestion: "What was your first school?",
    securityAnswer: "Example answer",
  };
  const student = profile({
    id: "pending-student",
    firebase_uid: "pending-firebase-id",
    role: "Student",
    status: "Pending",
    username: input.username,
    grade_section: input.gradeSection,
  });
  let statusUpdates = 0;
  let claimedStatus: AccountStatus | undefined;
  const repository = {
    findRegistration: async () => null,
    completeRegistration: async () => ({
      registrationId: student.id,
      username: student.username,
      role: "Student" as const,
      status: "Pending" as const,
      school: student.school,
    }),
    findByFirebaseUid: async () => student,
    updateUserStatus: async (_id: string, status: AccountStatus) => {
      statusUpdates += 1;
      return { ...student, status };
    },
  } as unknown as AuthRepository;
  const identity = {
    createUser: async () => ({ uid: student.firebase_uid }),
    setClaims: async (_uid: string, claims: { role: Role; status: AccountStatus }) => {
      claimedStatus = claims.status;
    },
  } as unknown as IdentityProvider;
  const mirror = { put: async () => undefined } as unknown as ProfileMirror;
  const passwords: PasswordHasher = {
    hash: async () => "hash",
    compare: async () => false,
  };
  const admin = {
    getSettings: async () => ({
      atRiskThreshold: 50,
      approvalRequired: false,
      sessionCacheMinutes: 1440,
    }),
  } as unknown as AdminRepository;
  const service = new AuthService(
    repository,
    identity,
    mirror,
    passwords,
    "test-key",
    student.school,
    admin,
  );

  const result = await service.register(input, "pending-student-request");

  assert.equal(result.receipt.status, "Pending");
  assert.equal(statusUpdates, 0);
  assert.equal(claimedStatus, "Pending");
});

test("Parent registration keeps unresolved student usernames pending for admin review", async () => {
  const input: RegistrationInput = {
    role: "Parent",
    fullName: "Pending Parent",
    username: "pending.parent",
    email: "pending.parent@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    parentId: "MAU-PARENT-009",
    linkedStudentUsername: "not_registered_yet",
    securityQuestion: "What was your first school?",
    securityAnswer: "Example answer",
  };
  const parent = profile({
    id: "pending-parent",
    firebase_uid: "pending-parent-firebase",
    role: "Parent",
    status: "Pending",
    username: input.username,
  });
  let studentLookupCount = 0;
  let receivedLinkedUsername: string | undefined;
  let claimedStatus: AccountStatus | undefined;
  const repository = {
    findRegistration: async () => null,
    completeRegistration: async (command: {
      input: RegistrationInput;
    }) => {
      receivedLinkedUsername = command.input.linkedStudentUsername;
      return {
        registrationId: parent.id,
        username: parent.username,
        role: "Parent" as const,
        status: "Pending" as const,
        school: parent.school,
      };
    },
    findStudentByUsername: async () => {
      studentLookupCount += 1;
      return null;
    },
    findByFirebaseUid: async () => parent,
  } as unknown as AuthRepository;
  const identity = {
    createUser: async () => ({ uid: parent.firebase_uid }),
    setClaims: async (_uid: string, claims: { status: AccountStatus }) => {
      claimedStatus = claims.status;
    },
  } as unknown as IdentityProvider;
  const mirror = { put: async () => undefined } as unknown as ProfileMirror;
  const service = new AuthService(
    repository,
    identity,
    mirror,
    { hash: async () => "hash", compare: async () => false },
    "test-key",
    parent.school,
  );

  const result = await service.register(input, "parent-unresolved-child");

  assert.equal(result.receipt.status, "Pending");
  assert.equal(receivedLinkedUsername, "not_registered_yet");
  assert.equal(studentLookupCount, 0);
  assert.equal(claimedStatus, "Pending");
});

test("completed registration response replays by Idempotency-Key", async () => {
  const input: RegistrationInput = {
    role: "Student",
    fullName: "Sample Learner",
    username: "sample.learner",
    email: "learner@example.edu",
    password: "A-long-safe-password-123",
    school: "MAU Community School",
    gradeSection: "Grade 8 / Section A",
    gender: "Female",
    proofReference: "ID-REF-03",
    securityQuestion: "What was your first school?",
    securityAnswer: "Example answer",
  };
  let record: RegistrationRecord | null = null;
  const user = profile({
    id: "registration-id",
    firebase_uid: "firebase-id",
    role: "Student",
    status: "Pending",
    username: input.username,
  });
  let createCount = 0;
  let mirrorCount = 0;
  const repository = {
    findRegistration: async () => record,
    completeRegistration: async (command: {
      requestFingerprint: string;
      firebaseUid: string;
      input: RegistrationInput;
    }) => {
      const response = {
        registrationId: user.id,
        username: user.username,
        role: "Student" as const,
        status: "Pending" as const,
        school: user.school,
      };
      record = {
        request_fingerprint: command.requestFingerprint,
        firebase_uid: command.firebaseUid,
        response,
      };
      return response;
    },
    findByFirebaseUid: async () => user,
    findStudentByUsername: async () => null,
  } as unknown as AuthRepository;
  const identity = {
    createUser: async () => {
      createCount += 1;
      return { uid: user.firebase_uid };
    },
    setClaims: async () => undefined,
  } as unknown as IdentityProvider;
  const mirror = {
    put: async () => {
      mirrorCount += 1;
    },
  } as unknown as ProfileMirror;
  const passwords: PasswordHasher = {
    hash: async () => "bcrypt-hash",
    compare: async () => false,
  };
  const service = new AuthService(repository, identity, mirror, passwords, "test-key", user.school);

  const first = await service.register(input, "request-id-0001");
  const replay = await service.register(input, "request-id-0001");
  assert.equal(first.replayed, false);
  assert.equal(replay.replayed, true);
  assert.deepEqual(replay.receipt, first.receipt);
  assert.equal(createCount, 1);
  assert.equal(mirrorCount, 2);

  await assert.rejects(
    service.register({ ...input, fullName: "Changed Name" }, "request-id-0001"),
    { code: "IDEMPOTENCY_KEY_REUSED" },
  );
  assert.equal(createCount, 1);
});

function profile(overrides: Partial<UserProfile> = {}): UserProfile {
  return {
    id: "user-id",
    firebase_uid: "firebase-uid",
    role: "Student",
    full_name: "Sample User",
    username: "sample.user",
    school: "MAU Community School",
    status: "Active",
    security_question: "Question?",
    security_answer_hash: "bcrypt-hash",
    created_at: "2026-01-01T00:00:00.000Z",
    updated_at: "2026-01-01T00:00:00.000Z",
    ...overrides,
  };
}
