import assert from "node:assert/strict";
import { test } from "node:test";
import { LearningService } from "../src/application/learning-service";
import {
  AdminRepository,
  AuthRepository,
  LearningRepository,
} from "../src/application/ports";
import { HttpError } from "../src/domain/errors";
import { LearningMaterial } from "../src/domain/learning-models";
import { UserProfile } from "../src/domain/models";
import {
  studentBookFilterSchema,
  studentMaterialProgressSchema,
  studentSubjectContentFilterSchema,
} from "../src/domain/validation";

const now = new Date().toISOString();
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
  created_at: now,
  updated_at: now,
};

function book(overrides: Partial<LearningMaterial> = {}): LearningMaterial {
  return {
    id: "material-primary-id",
    materialId: "material-public-id",
    title: "Number Systems",
    type: "Textbook",
    subject: "Mathematics",
    grade: "Grade 8",
    chapter: "Chapters 1-2",
    examYear: null,
    content: "Rational numbers can be written as a/b.",
    filePath: null,
    fileUrl: null,
    fileName: null,
    fileSize: null,
    mimeType: null,
    bookCategory: "textbook",
    chapterId: null,
    gradeLevel: 8,
    authorOrSource: "MAU Curriculum Team",
    materialType: "textbook",
    fileFormat: "text",
    contentJson: {
      chapters: [
        { title: "Chapter 1" },
        { title: "Chapter 2" },
      ],
    },
    fileSizeLabel: "Available in app",
    isPublished: true,
    sourceType: null,
    videoUrl: null,
    createdBy: "teacher-id",
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

function createService(options: {
  role?: UserProfile["role"];
  gradeSection?: string;
  materials?: LearningMaterial[];
} = {}) {
  const activeStudent = {
    ...student,
    role: options.role ?? "Student",
    grade_section: options.gradeSection ?? "Grade 8 - A",
  } as UserProfile;
  let savedProgress: unknown;
  const users = {
    findByFirebaseUid: async () => activeStudent,
  } as unknown as AuthRepository;
  const learning = {
    listMaterials: async () => options.materials ?? [book()],
    getMaterial: async (id: string) =>
      (options.materials ?? [book()]).find(
        (material) => material.id === id || material.materialId === id,
      ) ?? null,
    listStudentMaterialProgress: async (_studentId: string, ids: string[]) =>
      ids.map((materialId) => ({
        id: "progress-id",
        studentId: student.id,
        materialId,
        lastChapterIndex: 1,
        progressPercent: 50,
        isCompleted: false,
        lastReadAt: now,
      })),
    upsertStudentMaterialProgress: async (studentId: string, input: unknown) => {
      savedProgress = { studentId, ...input as object };
      return savedProgress;
    },
  } as unknown as LearningRepository;
  return {
    service: new LearningService(users, learning, {} as AdminRepository, null),
    get savedProgress() {
      return savedProgress;
    },
  };
}

test("student book listing is subject/grade/type/search scoped and merges progress", async () => {
  const fixture = createService({
    materials: [
      book(),
      book({
        id: "note-id",
        materialId: "note-material-id",
        title: "Fractions Notes",
        type: "PDF Notes",
        materialType: "pdf_note",
        bookCategory: "notes",
      }),
      book({
        id: "unpublished-id",
        isPublished: false,
        title: "Draft",
      }),
      book({ id: "other-grade-id", grade: "Grade 9", gradeLevel: null }),
    ],
  });

  const results = await fixture.service.listStudentBooks("student-uid", "Mathematics", {
    type: "pdf_note",
    q: "fractions",
  });

  assert.equal(results.length, 1);
  assert.equal(results[0].id, "note-id");
  assert.equal(results[0].progressPercent, 50);
  assert.equal(results[0].lastChapterIndex, 1);
});

test("student book detail rejects unpublished, wrong-grade, and non-student access", async () => {
  const wrongGrade = createService({
    materials: [book({ grade: "Grade 9", gradeLevel: null })],
  });
  await assert.rejects(
    wrongGrade.service.getStudentBook("student-uid", "material-primary-id"),
    (error: unknown) => error instanceof HttpError && error.status === 403,
  );

  const unpublished = createService({
    materials: [book({ isPublished: false })],
  });
  await assert.rejects(
    unpublished.service.getStudentBook("student-uid", "material-primary-id"),
    (error: unknown) => error instanceof HttpError && error.status === 404,
  );

  const teacher = createService({ role: "Teacher" });
  await assert.rejects(
    teacher.service.getStudentBook("student-uid", "material-primary-id"),
    (error: unknown) => error instanceof HttpError && error.status === 403,
  );
});

test("student book progress validates chapter bounds and upserts only the authenticated student", async () => {
  const fixture = createService();
  const progress = await fixture.service.updateStudentBookProgress(
    "student-uid",
    "material-public-id",
    { lastChapterIndex: 1, progressPercent: 75 },
  );
  assert.deepEqual(progress, {
    studentId: "student-id",
    materialId: "material-public-id",
    lastChapterIndex: 1,
    progressPercent: 75,
  });
  await assert.rejects(
    fixture.service.updateStudentBookProgress(
      "student-uid",
      "material-public-id",
      { lastChapterIndex: 2, progressPercent: 100 },
    ),
    (error: unknown) => error instanceof HttpError && error.status === 400,
  );
});

test("book download returns a structured readable fallback when no file is attached", async () => {
  const fixture = createService();
  const response = await fixture.service.getStudentBookDownload(
    "student-uid",
    "material-primary-id",
  );
  assert.equal(response.contentType, "application/json");
  assert.equal(Array.isArray(response.contentJson.chapters), true);
});

test("student Books query and progress bodies validate supported filters and bounds", () => {
  assert.equal(studentBookFilterSchema.safeParse({
    type: "recommendation",
    chapterId: "chapter-1",
    q: "systems",
  }).success, true);
  assert.equal(studentBookFilterSchema.safeParse({ type: "past_exam" }).success, false);
  assert.equal(studentSubjectContentFilterSchema.safeParse({
    type: "past_exam",
    year: "2016 E.C.",
  }).success, true);
  assert.equal(studentSubjectContentFilterSchema.safeParse({
    type: "all",
  }).success, false);
  assert.equal(studentMaterialProgressSchema.safeParse({
    lastChapterIndex: 0,
    progressPercent: 100,
  }).success, true);
  assert.equal(studentMaterialProgressSchema.safeParse({
    lastChapterIndex: -1,
    progressPercent: 101,
  }).success, false);
});
