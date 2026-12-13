import { createHmac, timingSafeEqual } from "node:crypto";
import { AdminRepository, AuthRepository, LearningRepository } from "./ports";
import { AdminUser } from "../domain/admin-models";
import { HttpError } from "../domain/errors";
import {
  GRADE_8_SUBJECTS,
  SAAMEP_PAST_EXAM_YEARS,
  LearningQuizFilter,
  LearningQuizInput,
  LearningFilter,
  LearningMaterial,
  LearningMaterialInput,
  LearningQuestionInput,
  LearningVideoFilter,
  LearningVideoInput,
  QuizAnswerKey,
  QuizQuestionInput,
  QuizResultAnswer,
  QuizAttempt,
  QuizAttemptInput,
  StudyPlanDay,
  StudyPlanInput,
  TeacherAnalyticsFilter,
  TeacherAnalyticsReport,
  TeacherAnalyticsAtRiskStudent,
  TeacherStudyPlanQueueItem,
  TeacherContributionSummary,
  StudentExamPaper,
  StudentExamSession,
  SaamepExamMode,
  TeacherStudentDetail,
  TeacherStudentSummary,
  ParentChildSummary,
  ParentLinkRequestSummary,
  RegionalResultFilter,
  RegionalResultUploadInput,
} from "../domain/learning-models";
import { UserProfile } from "../domain/models";
import { Language, localizeMessage } from "../domain/language";
import { extractYouTubeVideoId } from "../domain/youtube";

const materialFileMimeTypes: Record<string, string> = {
  pdf: "application/pdf",
  doc: "application/msword",
  docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
};
const regionalExamSubjectCodes: Record<string, string> = {
  Mathematics: "MATH",
  English: "ENG",
  "General Science": "SCI",
  "ሕብረተሰብ": "SOC",
  Citizenship: "CIV",
  "አማርኛ": "AMH",
};

function regionalExamPin(subject: string, year: string): string {
  const code = regionalExamSubjectCodes[subject];
  if (!code) return "";
  const key = `SAAMEP_EXAM_PIN_${code}_${year.slice(0, 4)}`;
  return process.env[key]?.trim() ||
    process.env.SAAMEP_EXAM_SESSION_PIN?.trim() ||
    "";
}

function secureStringEquals(candidate: string, expected: string): boolean {
  const candidateBytes = Buffer.from(candidate);
  const expectedBytes = Buffer.from(expected);
  return candidateBytes.length === expectedBytes.length &&
    timingSafeEqual(candidateBytes, expectedBytes);
}

function normalizeGoogleDriveUrl(url: URL): string {
  const isDrive = url.hostname === "drive.google.com" ||
    url.hostname === "www.drive.google.com";
  if (!isDrive) return url.toString();
  const fileId = url.pathname.match(/\/file\/d\/([^/]+)/)?.[1] ??
    url.searchParams.get("id");
  if (!fileId || !/^[a-zA-Z0-9_-]+$/.test(fileId)) {
    throw new HttpError(400, "INVALID_GOOGLE_DRIVE_URL", "The Google Drive URL does not contain a valid file ID.");
  }
  return `https://drive.google.com/uc?export=download&id=${encodeURIComponent(fileId)}`;
}

function materialFileMimeType(fileName: string): string | undefined {
  const extensionIndex = fileName.lastIndexOf(".");
  if (extensionIndex <= 0 || extensionIndex === fileName.length - 1) {
    return undefined;
  }
  return materialFileMimeTypes[
    fileName.substring(extensionIndex + 1).toLowerCase()
  ];
}

function generatedAmharicPlanDays(
  durationDays: 3 | 7,
  chapters: string[],
): StudyPlanDay[] {
  const phases = durationDays === 3
    ? [
        ["የጽንሰ ሀሳብና የመጽሐፍ ጥናት", ["የምዕራፉን ዋና ሀሳቦች ያንብቡና ያጠቃልሉ።", "ሁለት የመጽሐፍ ምሳሌዎችን ይስሩ።"]],
        ["የቪዲዮ ትምህርትና የተመራ ማስታወሻ", ["የምዕራፉን ቪዲዮ ትምህርት ይመልከቱ።", "የተመራ ማስታወሻ ይጻፉና አንድ ጥያቄ ይመዝግቡ።"]],
        ["ስህተትን ማረምና የብቃት ዳግም ፈተና", ["ያመለጡ ጥያቄዎችን ያብራሩና ስህተቱን ያርሙ።", "የምዕራፉን ፈተና ደግመው ይውሰዱ።"]],
      ]
    : [
        ["የጽንሰ ሀሳብ ካርታ", ["የምዕራፉን መግቢያ ያንብቡና ቁልፍ ቃላትን ይግለጹ።", "ከመጽሐፉ የጽንሰ ሀሳብ ካርታ ይሳሉ።"]],
        ["የመጽሐፍ ልምምድ", ["በምዕራፉ ያሉ የተፈቱ ምሳሌዎችን ያጠኑ።", "ሶስት የክፍል መጨረሻ ልምምዶችን ይስሩ።"]],
        ["የቪዲዮ ትምህርት", ["የምዕራፉን ቪዲዮ ይመልከቱ።", "በአንድ ምሳሌ የተጠቀሙትን ደረጃዎች ይመዝግቡ።"]],
        ["የተመራ ማስታወሻ", ["ቪዲዮውን ደግመው ይመልከቱና ማስታወሻ ይሙሉ።", "ትምህርቱን ሳያዩ በአጭሩ ያጠቃልሉ።"]],
        ["ስህተትን መከለስ", ["ያመለጡ ጥያቄዎችን ይክፈቱና ማብራሪያውን ይጠቀሙ።", "ትክክለኛውን ምክንያት በራስዎ አባባል ይጻፉ።"]],
        ["በደካማ ንዑስ ርዕስ ላይ ልምምድ", ["ከደካማው ንዑስ ርዕስ ጥያቄዎችን ይስሩ።", "እያንዳንዱን የተሳሳተ መልስ ያረጋግጡና ያብራሩ።"]],
        ["የብቃት ዳግም ፈተና", ["የምዕራፉን ፈተና ወይም ያለፈ ፈተና ደግመው ይውሰዱ።", "የቀሩ ክፍተቶችን ይከልሱ።"]],
      ];
  return phases.map(([focus, tasks], index) => ({
    day: index + 1,
    chapter: chapters[index % chapters.length],
    focus: focus as string,
    tasks: tasks as string[],
    completed: false,
  }));
}

export interface ExplanationGenerator {
  readonly modelUsed?: string;
  explain(input: {
    grade: string;
    subject: string;
    chapter: string;
    question: string;
    options: string[];
    correctAnswer: string;
    studentAnswer: string;
    language: Language;
  }): Promise<string>;
}

export class LearningService {
  constructor(
    private readonly users: AuthRepository,
    private readonly learning: LearningRepository,
    private readonly admin: AdminRepository,
    private readonly explanations: ExplanationGenerator | null,
  ) {}

  async listMaterials(uid: string, filter: LearningFilter) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    const scopedFilter = user.role === "Student"
      ? this.gradeRestrictedFilter(user, filter)
      : this.grade8Filter(filter);
    return this.learning.listMaterials(
      scopedFilter,
    );
  }

  async listStudentBooks(
    uid: string,
    subject: string,
    filter: { type?: string; chapterId?: string; q?: string },
  ) {
    const student = await this.requireRole(uid, ["Student"]);
    const grade = this.assignedGrade(student);
    if (Number(grade.match(/\d+/)?.[0]) !== 8) {
      throw new HttpError(403, "STUDENT_GRADE_UNSUPPORTED", "Books are available only for Grade 8.");
    }
    if (!GRADE_8_SUBJECTS.includes(subject as (typeof GRADE_8_SUBJECTS)[number])) {
      throw new HttpError(400, "SUBJECT_NOT_SUPPORTED", "Books are available only for the six MAU subjects.");
    }
    const materials = await this.learning.listMaterials({ subject, grade });
    const published = materials.filter((material) => material.isPublished !== false);
    const matching = published.filter((material) => {
      if (["Past Exam", "past_exam"].includes(material.type) &&
          !SAAMEP_PAST_EXAM_YEARS.includes(
            (material.examYear ?? "") as typeof SAAMEP_PAST_EXAM_YEARS[number],
          )) {
        return false;
      }
      const type = material.materialType ?? (
        material.type === "Textbook" ? "textbook" :
          material.type === "Reference Book" ? "recommendation" :
            material.type === "PDF Notes" ? "pdf_note" : null
      );
      if (filter.type && type !== filter.type) return false;
      if (filter.chapterId && material.chapterId !== filter.chapterId) return false;
      const query = filter.q?.toLocaleLowerCase();
      return !query || [material.title, material.subject, material.chapter, material.authorOrSource]
        .some((value) => value?.toLocaleLowerCase().includes(query));
    });
    const progress = await this.learning.listStudentMaterialProgress(
      student.id,
      matching.map((material) => material.materialId ?? material.id),
    );
    const progressByMaterialId = new Map(progress.map((entry) => [entry.materialId, entry]));
    return matching.map((material) => {
      const record = progressByMaterialId.get(material.materialId ?? material.id);
      return {
        ...material,
        progressPercent: record?.progressPercent ?? 0,
        lastChapterIndex: record?.lastChapterIndex ?? 0,
        isCompleted: record?.isCompleted ?? false,
        lastReadAt: record?.lastReadAt ?? null,
      };
    });
  }

  async getStudentBook(uid: string, id: string) {
    const student = await this.requireRole(uid, ["Student"]);
    const material = this.requireStudentBookAccess(
      student,
      await this.learning.getMaterial(id),
    );
    const key = material.materialId ?? material.id;
    const progress = await this.learning.listStudentMaterialProgress(student.id, [key]);
    return {
      ...material,
      progressPercent: progress[0]?.progressPercent ?? 0,
      lastChapterIndex: progress[0]?.lastChapterIndex ?? 0,
      isCompleted: progress[0]?.isCompleted ?? false,
      lastReadAt: progress[0]?.lastReadAt ?? null,
    };
  }

  async getStudentBookDownload(uid: string, id: string) {
    const student = await this.requireRole(uid, ["Student"]);
    const material = this.requireStudentBookAccess(
      student,
      await this.learning.getMaterial(id),
    );
    if (!material.filePath && !material.fileUrl) {
      return {
        contentType: "application/json",
        fileName: material.fileName ?? `${material.title}.json`,
        contentJson: material.contentJson ?? {
          chapters: material.content
            ? [{ title: material.chapter, sections: [{ heading: material.title, body: material.content }] }]
            : [],
        },
      };
    }
    return {
      downloadUrl: material.filePath
        ? await this.learning.createMaterialDownload(
            material.filePath,
            material.fileName ?? undefined,
          )
        : material.fileUrl!,
      contentType: material.mimeType ?? "application/octet-stream",
      fileName: material.fileName ?? material.title,
    };
  }

  async updateStudentBookProgress(
    uid: string,
    id: string,
    input: { lastChapterIndex: number; progressPercent: number },
  ) {
    const student = await this.requireRole(uid, ["Student"]);
    const material = this.requireStudentBookAccess(
      student,
      await this.learning.getMaterial(id),
    );
    const chapters = material.contentJson?.chapters;
    const chapterCount =
      Array.isArray(chapters) && chapters.length > 0 ? chapters.length : 1;
    if (input.lastChapterIndex >= chapterCount) {
      throw new HttpError(400, "CHAPTER_INDEX_INVALID", "The requested chapter is outside this book.");
    }
    return this.learning.upsertStudentMaterialProgress(student.id, {
      materialId: material.materialId ?? material.id,
      lastChapterIndex: input.lastChapterIndex,
      progressPercent: input.progressPercent,
    });
  }

  private requireStudentBookAccess(
    student: UserProfile,
    material: LearningMaterial | null,
  ): LearningMaterial {
    const gradeLevel = Number(this.assignedGrade(student).match(/\d+/)?.[0]);
    if (gradeLevel !== 8) {
      throw new HttpError(403, "STUDENT_GRADE_UNSUPPORTED", "Books are available only for Grade 8.");
    }
    if (!material || material.isPublished === false) {
      throw new HttpError(404, "MATERIAL_NOT_FOUND", "The requested published book was not found.");
    }
    if (this.normalizeGrade(material.grade) !== this.assignedGrade(student)) {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "This book is outside your assigned grade.");
    }
    return material;
  }

  async getStudentSubjectCatalog(uid: string) {
    const student = await this.requireRole(uid, ["Student"]);
    const grade = this.quizGrade(student);
    const gradeLabel = `Grade ${grade}`;
    const [materials, quizzes, studentPastExams, videos, attempts] = await Promise.all([
      this.listMaterials(uid, { grade: gradeLabel }),
      this.listQuizzes(uid, { grade, examType: "CHAPTER_QUIZ" }),
      this.listQuizzes(uid, { grade, examType: "PAST_EXAM" }),
      this.listVideos(uid, { grade }),
      this.learning.listQuizAttempts(student.id),
    ]);

    return GRADE_8_SUBJECTS.map((subject) => {
      const subjectMaterials = materials.filter((item) =>
        item.subject === subject && item.isPublished !== false,
      );
      const subjectQuizzes = quizzes.filter((item) => item.subject === subject);
      const subjectPastExams = studentPastExams.filter((item) => item.subject === subject);
      const subjectVideos = videos.filter((item) => item.subject === subject);
      const subjectAttempts = attempts.filter((item) => item.subject === subject);
      const bookCount = subjectMaterials.filter((item) =>
        ["Textbook", "Reference Book", "PDF Notes"].includes(item.type),
      ).length;
      const pastExamCount =
        subjectPastExams.length +
        subjectMaterials.filter((item) =>
          ["Past Exam", "past_exam"].includes(item.type),
        ).length;
      const mastery = subjectAttempts.length === 0
        ? null
        : subjectAttempts.reduce((total, item) => total + item.percentage, 0) /
          subjectAttempts.length;
      const counts = {
        books: bookCount,
        quizzes: subjectQuizzes.length,
        pastExams: pastExamCount,
        videos: subjectVideos.length,
      };
      return {
        courseId: subject,
        subject,
        grade,
        counts,
        book_count: counts.books,
        quiz_count: counts.quizzes,
        past_exam_count: counts.pastExams,
        video_count: counts.videos,
        mastery_summary: {
          average: mastery,
          attempts: subjectAttempts.length,
        },
      };
    });
  }

  async getStudentAnalytics(uid: string) {
    const student = await this.requireRole(uid, ["Student"]);
    if (student.school !== "MAU Community School") {
      throw new HttpError(
        403,
        "STUDENT_SCHOOL_UNSUPPORTED",
        "Student analytics are available only for MAU Community School.",
      );
    }
    const [allAttempts, performance, regionalResults] = await Promise.all([
      this.learning.listQuizAttempts(student.id),
      this.learning.listStudentChapterPerformance(student.id),
      this.learning.listOfficialRegionalResults(student.id),
    ]);
    const regionalAttempts = regionalResults.map((result): QuizAttempt => ({
      id: result.id,
      studentUserId: result.student_id,
      subject: result.subject,
      assessment: `Regional examination - ${result.exam_year}`,
      score: result.score,
      total: result.total_questions,
      percentage: result.percentage,
      answers: [],
      review: [],
      completedAt: result.published_at,
      chapter: "Regional examination",
      examType: "PAST_EXAM",
      examYear: result.exam_year,
      grade: 8,
      examMode: "regional_exam",
      releaseStatus: "published",
      publishedAt: result.published_at,
      publishedByAdminId: result.published_by_admin_id,
    }));
    const attempts = [...new Map(
      [...allAttempts, ...regionalAttempts]
        .filter((attempt) => attempt.grade == null || attempt.grade === 8)
        .map((attempt) => [attempt.id, attempt]),
    ).values()];
    const average = attempts.length === 0
      ? 0
      : attempts.reduce((total, attempt) => total + attempt.percentage, 0) /
        attempts.length;
    const pastExamAttempts = attempts.filter(
      (attempt) => attempt.examType === "PAST_EXAM",
    );
    const readiness = pastExamAttempts.length === 0
      ? 0
      : pastExamAttempts.reduce(
        (total, attempt) => total + attempt.percentage,
        0,
      ) / pastExamAttempts.length;
    const statusFor = (score: number, hasAttempts: boolean) =>
      !hasAttempts ? "Not Started" : score >= 80 ? "Excellent" : score >= 50 ? "Good" : "At-Risk";
    const buckets = {
      excellent: attempts.filter((attempt) => attempt.percentage >= 80).length,
      good: attempts.filter(
        (attempt) => attempt.percentage >= 50 && attempt.percentage < 80,
      ).length,
      atRisk: attempts.filter((attempt) => attempt.percentage < 50).length,
    };
    const chapterGroups = new Map<
      string,
      { subject: string; chapter: string; weightedScore: number; attempts: number }
    >();
    for (const row of performance) {
      if (!GRADE_8_SUBJECTS.includes(row.subject as (typeof GRADE_8_SUBJECTS)[number])) {
        continue;
      }
      const key = `${row.subject}\u0000${row.chapter}`;
      const current = chapterGroups.get(key) ?? {
        subject: row.subject,
        chapter: row.chapter,
        weightedScore: 0,
        attempts: 0,
      };
      current.weightedScore += row.percentage * row.attempts;
      current.attempts += row.attempts;
      chapterGroups.set(key, current);
    }
    const resultChapters = new Map<
      string,
      { subject: string; chapter: string; scoreTotal: number; attempts: number }
    >();
    for (const attempt of attempts) {
      const reviewedChapters = new Map<
        string,
        { subject: string; chapter: string; correct: number; total: number }
      >();
      for (const item of attempt.review ?? []) {
        if (!GRADE_8_SUBJECTS.includes(item.subject as (typeof GRADE_8_SUBJECTS)[number])) {
          continue;
        }
        const key = `${item.subject}\u0000${item.chapter}`;
        const current = reviewedChapters.get(key) ?? {
          subject: item.subject,
          chapter: item.chapter,
          correct: 0,
          total: 0,
        };
        current.total += 1;
        if (item.answerIndex === item.correctIndex) current.correct += 1;
        reviewedChapters.set(key, current);
      }
      if (
        reviewedChapters.size === 0 &&
        GRADE_8_SUBJECTS.includes(attempt.subject as (typeof GRADE_8_SUBJECTS)[number]) &&
        attempt.chapter &&
        attempt.total > 0
      ) {
        reviewedChapters.set(`${attempt.subject}\u0000${attempt.chapter}`, {
          subject: attempt.subject,
          chapter: attempt.chapter,
          correct: attempt.score,
          total: attempt.total,
        });
      }
      for (const [key, chapter] of reviewedChapters) {
        if (chapterGroups.has(key) || chapter.total === 0) continue;
        const current = resultChapters.get(key) ?? {
          subject: chapter.subject,
          chapter: chapter.chapter,
          scoreTotal: 0,
          attempts: 0,
        };
        current.scoreTotal += 100 * chapter.correct / chapter.total;
        current.attempts += 1;
        resultChapters.set(key, current);
      }
    }
    for (const [key, chapter] of resultChapters) {
      chapterGroups.set(key, {
        subject: chapter.subject,
        chapter: chapter.chapter,
        weightedScore: chapter.scoreTotal,
        attempts: chapter.attempts,
      });
    }
    const chapterMastery = [...chapterGroups.values()].map((chapter) => {
      const average = chapter.attempts === 0
        ? 0
        : chapter.weightedScore / chapter.attempts;
      return {
        subject: chapter.subject,
        chapter: chapter.chapter,
        average,
        attempts: chapter.attempts,
        status: statusFor(average, chapter.attempts > 0),
      };
    });
    return {
      overallAverage: average,
      totalAttempts: attempts.length,
      ministryExamReadiness: readiness,
      ministryExamAttempts: pastExamAttempts.length,
      masteryDistribution: buckets,
      subjectMastery: GRADE_8_SUBJECTS.map((subject) => {
        const subjectAttempts = attempts.filter(
          (attempt) => attempt.subject === subject,
        );
        return {
          subject,
          average: subjectAttempts.length === 0
            ? 0
            : subjectAttempts.reduce(
                (total, attempt) => total + attempt.percentage,
                0,
              ) / subjectAttempts.length,
          attempts: subjectAttempts.length,
          status: statusFor(
            subjectAttempts.length === 0
              ? 0
              : subjectAttempts.reduce(
                  (total, attempt) => total + attempt.percentage,
                  0,
                ) / subjectAttempts.length,
            subjectAttempts.length > 0,
          ),
        };
      }),
      chapterMastery,
      history: attempts,
    };
  }

  async listVideos(uid: string, filter: LearningVideoFilter) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    if (user.role === "Student") {
      const grade = this.quizGrade(user);
      if (filter.grade !== undefined && filter.grade !== grade) {
        throw new HttpError(403, "GRADE_ACCESS_DENIED", "Students can only access videos for their assigned grade.");
      }
      return this.learning.listVideos({ ...filter, grade }, undefined);
    }
    if (filter.grade !== undefined && filter.grade !== 8) {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "Learning videos are limited to Grade 8.");
    }
    return this.learning.listVideos(
      { ...filter, grade: 8 },
      user.role === "Teacher" ? user.id : undefined,
    );
  }

  async createVideo(uid: string, input: LearningVideoInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateVideo(input);
    return this.learning.createVideo(author.id, input);
  }

  async updateVideo(uid: string, id: string, input: LearningVideoInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = await this.learning.getVideo(id);
    this.requireOwnership(author, existing?.teacherId, "VIDEO_NOT_FOUND");
    this.validateVideo(input);
    return this.learning.updateVideo(id, input);
  }

  async deleteVideo(uid: string, id: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = await this.learning.getVideo(id);
    this.requireOwnership(author, existing?.teacherId, "VIDEO_NOT_FOUND");
    await this.learning.deleteVideo(id);
  }

  async getAtRiskThreshold(uid: string) {
    await this.requireRole(uid, ["Student", "Teacher", "Parent", "Admin"]);
    return { atRiskThreshold: (await this.admin.getSettings()).atRiskThreshold };
  }

  async createMaterial(uid: string, input: LearningMaterialInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateMaterial(input);
    this.validateFileOwnership(input, author);
    return this.learning.createMaterial(author.id, input);
  }

  async uploadMaterial(
    uid: string,
    input: LearningMaterialInput,
    file: { originalName: string; temporaryPath: string; size: number },
    materialId?: string,
  ) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = materialId ? await this.learning.getMaterial(materialId) : null;
    if (materialId) this.requireOwnership(author, existing?.createdBy, "MATERIAL_NOT_FOUND");
    const mimeType = materialFileMimeType(file.originalName);
    if (!mimeType) {
      throw new HttpError(400, "UNSUPPORTED_FORMAT", "Unsupported Format");
    }
    if (file.size === 0 || file.size > 100 * 1024 * 1024) {
      throw new HttpError(400, "INVALID_FILE_SIZE", "Files must be between 1 byte and 100 MB.");
    }
    this.validateMaterial({
      ...input,
      filePath: input.filePath ?? "pending-upload",
    });
    const stored = await this.learning.storeMaterialFile(
      author.id,
      file.originalName,
      mimeType,
      file.temporaryPath,
    );
    let saved: Awaited<ReturnType<LearningRepository["createMaterial"]>>;
    try {
      saved = materialId
        ? await this.learning.updateMaterial(materialId, {
            ...input,
            filePath: stored.filePath,
            fileUrl: stored.fileUrl,
            fileName: file.originalName,
            fileSize: file.size,
            mimeType,
            sourceType: "upload",
          })
        : await this.learning.createMaterial(author.id, {
            ...input,
            filePath: stored.filePath,
            fileUrl: stored.fileUrl,
            fileName: file.originalName,
            fileSize: file.size,
            mimeType,
            sourceType: "upload",
          });
    } catch (error) {
      try {
        await this.learning.deleteMaterialFile(stored.filePath);
      } catch (cleanupError) {
        console.error("Uploaded material cleanup failed", cleanupError);
      }
      throw error;
    }
    if (existing?.filePath && !/^https?:\/\//i.test(existing.filePath)) {
      await this.learning.deleteMaterialFile(existing.filePath);
    }
    return saved;
  }

  async linkMaterial(uid: string, input: LearningMaterialInput, link: string, materialId?: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = materialId ? await this.learning.getMaterial(materialId) : null;
    if (materialId) this.requireOwnership(author, existing?.createdBy, "MATERIAL_NOT_FOUND");
    let url: URL;
    try {
      url = new URL(link);
    } catch {
      throw new HttpError(
        400,
        "INVALID_MATERIAL_URL",
        "Enter a valid PDF, Word, or Google Drive URL.",
      );
    }
    if (url.protocol !== "https:" && url.protocol !== "http:") {
      throw new HttpError(400, "INVALID_MATERIAL_URL", "Material links must use HTTP or HTTPS.");
    }
    const normalized = normalizeGoogleDriveUrl(url);
    const linkedInput = {
      ...input,
      filePath: normalized,
      fileUrl: normalized,
      sourceType: "link" as const,
      bookCategory: input.bookCategory ?? "textbook",
    };
    this.validateMaterial(linkedInput);
    const saved = materialId
      ? await this.learning.updateMaterial(materialId, linkedInput)
      : await this.learning.createMaterial(author.id, linkedInput);
    if (
      existing?.filePath &&
      !/^https?:\/\//i.test(existing.filePath) &&
      existing.filePath !== normalized
    ) {
      await this.learning.deleteMaterialFile(existing.filePath);
    }
    return saved;
  }

  async createMaterialUpload(uid: string, fileName: string, contentType: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    if (materialFileMimeType(fileName) !== contentType) {
      throw new HttpError(
        400,
        "UNSUPPORTED_FORMAT",
        "Upload a PDF, DOC, or DOCX file with its matching MIME type.",
      );
    }
    return this.learning.createMaterialUpload(author.id, fileName, contentType);
  }

  async createMaterialDownload(uid: string, id: string) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    const material = await this.learning.getMaterial(id);
    if (!material?.filePath) {
      throw new HttpError(
        404,
        "MATERIAL_FILE_NOT_FOUND",
        "This material does not have a downloadable file.",
      );
    }
    if (
      user.role === "Student" &&
      this.normalizeGrade(material.grade) !== this.assignedGrade(user)
    ) {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "This material is outside your assigned grade.");
    }
    return this.learning.createMaterialDownload(
      material.filePath,
      material.fileName ?? undefined,
    );
  }

  async updateMaterial(uid: string, id: string, input: LearningMaterialInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateMaterial(input);
    this.validateFileOwnership(input, author);
    const existing = await this.learning.getMaterial(id);
    this.requireOwnership(author, existing?.createdBy, "MATERIAL_NOT_FOUND");
    return this.learning.updateMaterial(id, input);
  }

  async deleteMaterial(uid: string, id: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = await this.learning.getMaterial(id);
    this.requireOwnership(author, existing?.createdBy, "MATERIAL_NOT_FOUND");
    await this.learning.deleteMaterial(id);
  }

  async listQuestions(uid: string, filter: LearningFilter) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    const scopedFilter = user.role === "Student"
      ? this.gradeRestrictedFilter(user, filter)
      : this.grade8Filter(filter);
    const questions = await this.learning.listQuestions(scopedFilter);
    if (user.role !== "Student") return questions;
    return questions.map((question) => ({
      id: question.id,
      subject: question.subject,
      grade: question.grade,
      chapter: question.chapter,
      ...(question.chapterAm == null ? {} : { chapterAm: question.chapterAm }),
      prompt: question.prompt,
      ...(question.promptAm == null ? {} : { promptAm: question.promptAm }),
      options: question.options,
      ...(question.optionsAm == null ? {} : { optionsAm: question.optionsAm }),
      createdBy: question.createdBy,
      createdAt: question.createdAt,
      updatedAt: question.updatedAt,
    }));
  }

  async listQuizQuestions(uid: string, filter: LearningFilter) {
    const student = await this.requireRole(uid, ["Student"]);
    const questions = await this.learning.listQuestions(this.gradeRestrictedFilter(student, filter));
    return questions.map((question) => ({
      id: question.id,
      subject: question.subject,
      grade: question.grade,
      chapter: question.chapter,
      ...(question.chapterAm == null ? {} : { chapterAm: question.chapterAm }),
      prompt: question.prompt,
      ...(question.promptAm == null ? {} : { promptAm: question.promptAm }),
      options: question.options,
      ...(question.optionsAm == null ? {} : { optionsAm: question.optionsAm }),
      createdBy: question.createdBy,
      createdAt: question.createdAt,
      updatedAt: question.updatedAt,
    }));
  }

  async createQuestion(uid: string, input: LearningQuestionInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateQuestion(input);
    return this.learning.createQuestion(author.id, input);
  }

  async updateQuestion(uid: string, id: string, input: LearningQuestionInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateQuestion(input);
    const existing = (await this.learning.getQuestions([id]))[0];
    this.requireOwnership(author, existing?.createdBy, "QUESTION_NOT_FOUND");
    return this.learning.updateQuestion(id, input);
  }

  async deleteQuestion(uid: string, id: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = (await this.learning.getQuestions([id]))[0];
    this.requireOwnership(author, existing?.createdBy, "QUESTION_NOT_FOUND");
    await this.learning.deleteQuestion(id);
  }

  async listQuizzes(uid: string, filter: LearningQuizFilter) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    const quizFilter = {
      ...filter,
      grade: 8,
      examType: filter.examType ?? "CHAPTER_QUIZ",
      ...(user.role === "Student" &&
        filter.examType !== "PAST_EXAM" &&
        filter.examMode === undefined
        ? { examMode: "practice" as const }
        : {}),
    };
    if (filter.grade !== undefined && filter.grade !== 8) {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "Quizzes are limited to Grade 8.");
    }
    if (user.role === "Student") {
      const grade = this.quizGrade(user);
      if (filter.grade !== undefined && filter.grade !== grade) {
        throw new HttpError(403, "GRADE_ACCESS_DENIED", "Students can only access quizzes for their assigned grade.");
      }
      const quizzes = await this.learning.listQuizzes(
        { ...quizFilter, grade },
        undefined,
        true,
      );
      return filter.examType === "PAST_EXAM"
        ? quizzes.filter((quiz) =>
          quiz.grade === 8 &&
          SAAMEP_PAST_EXAM_YEARS.includes(
            quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number],
          ))
        : quizzes;
    }
    const quizzes = await this.learning.listQuizzes(
      quizFilter,
      user.role === "Teacher" ? user.id : undefined,
      false,
    );
    return filter.examType === "PAST_EXAM"
      ? quizzes.filter((quiz) =>
        quiz.grade === 8 &&
        SAAMEP_PAST_EXAM_YEARS.includes(
          quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number],
        ))
      : quizzes;
  }

  async listStudentExams(
      uid: string,
      examMode: SaamepExamMode,
      examYear?: string,
    ): Promise<StudentExamPaper[]> {
      const student = await this.requireRole(uid, ["Student"]);
      this.quizGrade(student);
      if (student.school !== "MAU Community School") {
        throw new HttpError(403, "EXAM_SCHOOL_UNSUPPORTED", "Regional and mock exams are only available to MAU Community School students.");
      }
      if (examYear && !SAAMEP_PAST_EXAM_YEARS.includes(
        examYear as typeof SAAMEP_PAST_EXAM_YEARS[number],
      )) {
        throw new HttpError(400, "EXAM_YEAR_INVALID", "Select an academic year from 2015 E.C. through 2019 E.C.");
      }
      const quizzes = await this.learning.listQuizzes(
        { grade: 8, examMode },
        undefined,
        true,
      );
      return quizzes
        .filter((quiz) =>
          quiz.grade === 8 &&
          quiz.examMode === examMode &&
          quiz.examYear != null &&
          SAAMEP_PAST_EXAM_YEARS.includes(
            quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number],
          ) &&
          (!examYear || quiz.examYear === examYear) &&
          ((examMode !== "regional_exam" && quiz.isComprehensive === true) ||
            GRADE_8_SUBJECTS.some((subject) => subject === quiz.subject)),
        )
        .map((quiz) => ({
          id: quiz.id,
          title: quiz.title,
          ...(quiz.titleAm == null ? {} : { titleAm: quiz.titleAm }),
          subject: quiz.isComprehensive ? "All Subjects" : quiz.subject,
          examMode,
          examYear: quiz.examYear!,
          durationMinutes: quiz.durationMinutes,
          questionCount: quiz.questionCount ?? 0,
          isComprehensive: quiz.isComprehensive === true,
        }));
    }

  async unlockStudentExam(
      uid: string,
      examId: string,
      input: { pin?: string; ethicsCertified?: boolean },
    ): Promise<StudentExamSession> {
      const student = await this.requireRole(uid, ["Student"]);
      this.quizGrade(student);
      if (student.school !== "MAU Community School") {
        throw new HttpError(403, "EXAM_SCHOOL_UNSUPPORTED", "Regional and mock exams are only available to MAU Community School students.");
      }
      const quiz = await this.learning.getQuiz(examId);
      if (!quiz || !quiz.isPublished || quiz.grade !== 8 ||
          (quiz.examMode !== "mock_exam" && quiz.examMode !== "regional_exam") ||
          !quiz.examYear || !SAAMEP_PAST_EXAM_YEARS.includes(
            quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number],
          )) {
        throw new HttpError(404, "EXAM_NOT_FOUND", "The requested Grade 8 examination paper was not found.");
      }
      if (quiz.examMode === "regional_exam" &&
          (quiz.isComprehensive ||
           !GRADE_8_SUBJECTS.includes(quiz.subject as (typeof GRADE_8_SUBJECTS)[number]))) {
        throw new HttpError(404, "EXAM_NOT_FOUND", "The requested regional examination paper was not found.");
      }
      if (quiz.examMode === "regional_exam") {
        if (input.ethicsCertified !== true) {
          throw new HttpError(400, "EXAM_ETHICS_REQUIRED", "Confirm the examination ethics certification before unlocking this paper.");
        }
        const expectedPin = regionalExamPin(quiz.subject, quiz.examYear);
        if (!expectedPin || !secureStringEquals(input.pin ?? "", expectedPin)) {
          throw new HttpError(403, "EXAM_PIN_INVALID", "The invigilator session PIN is incorrect.");
        }
      }
      const questions = await this.learning.listQuizQuestions(quiz.id, false);
      if (questions.length === 0) {
        throw new HttpError(409, "EXAM_QUESTIONS_UNAVAILABLE", "This examination paper has no published questions.");
      }
      return {
        sessionToken: this.createExamSessionToken(student.id, quiz.id),
        paper: {
          id: quiz.id,
          title: quiz.title,
          ...(quiz.titleAm == null ? {} : { titleAm: quiz.titleAm }),
          subject: quiz.isComprehensive ? "All Subjects" : quiz.subject,
          examMode: quiz.examMode,
          examYear: quiz.examYear,
          durationMinutes: quiz.durationMinutes,
          questionCount: questions.length,
          isComprehensive: quiz.isComprehensive === true,
        },
        questions: questions.map((question) => ({
          id: question.id,
          questionText: question.questionText,
          ...(question.questionTextAm == null
            ? {}
            : { questionTextAm: question.questionTextAm }),
          options: question.options,
          ...(question.optionsAm == null ? {} : { optionsAm: question.optionsAm }),
        })),
      };
    }

  async submitStudentExam(
      uid: string,
      examId: string,
      sessionToken: string,
      answers: QuizResultAnswer[],
      language: Language = "en",
    ) {
      const student = await this.requireRole(uid, ["Student"]);
      this.quizGrade(student);
      if (student.school !== "MAU Community School" ||
          !this.verifyExamSessionToken(sessionToken, student.id, examId)) {
        throw new HttpError(403, "EXAM_SESSION_INVALID", "Unlock this exam again before submitting your answers.");
      }
      const quiz = await this.learning.getQuiz(examId);
      if (!quiz || !quiz.isPublished || quiz.grade !== 8 ||
          (quiz.examMode !== "mock_exam" && quiz.examMode !== "regional_exam")) {
        throw new HttpError(404, "EXAM_NOT_FOUND", "The requested examination paper was not found.");
      }
      if (quiz.examMode === "regional_exam" &&
          (!quiz.examYear ||
           !SAAMEP_PAST_EXAM_YEARS.includes(quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number]) ||
           quiz.isComprehensive ||
           !GRADE_8_SUBJECTS.includes(quiz.subject as (typeof GRADE_8_SUBJECTS)[number]))) {
        throw new HttpError(404, "EXAM_NOT_FOUND", "The requested regional examination paper was not found.");
      }
      if (quiz.examMode === "regional_exam") {
        return this.recordRegionalExamSubmission(student, quiz, answers, language);
      }
      return this.recordLearningQuizSubmission(student, quiz, answers);
  }

  private async recordRegionalExamSubmission(
    student: UserProfile,
    quiz: NonNullable<Awaited<ReturnType<LearningRepository["getQuiz"]>>>,
    answers: QuizResultAnswer[],
    language: Language,
  ) {
    const questions = await this.learning.listQuizQuestions(quiz.id, true);
    if (questions.length === 0 ||
        questions.length !== answers.length ||
        new Set(answers.map((answer) => answer.questionId)).size !== answers.length ||
        questions.some((question) => !answers.some((answer) => answer.questionId === question.id))) {
      throw new HttpError(400, "QUIZ_ANSWERS_INVALID", "Submit one answer for every question in this quiz.");
    }
    if (!quiz.examYear ||
        !SAAMEP_PAST_EXAM_YEARS.includes(quiz.examYear as typeof SAAMEP_PAST_EXAM_YEARS[number]) ||
        !GRADE_8_SUBJECTS.includes(quiz.subject as (typeof GRADE_8_SUBJECTS)[number])) {
      throw new HttpError(400, "EXAM_SCOPE_INVALID", "Regional exams are limited to the supported Grade 8 subjects and years.");
    }
    const answerById = new Map(answers.map((answer) => [answer.questionId, answer.answer]));
    const review = questions.map((question) => {
      const correctIndex = "ABCD".indexOf(question.correctAnswer ?? "");
      if (correctIndex < 0) {
        throw new HttpError(503, "QUIZ_DATA_INVALID", "A stored quiz answer key is invalid.");
      }
      const answer = answerById.get(question.id) ?? null;
      return {
        questionId: question.id,
        subject: quiz.subject,
        chapter: quiz.chapter,
        prompt: question.questionText,
        options: question.options,
        correctIndex,
        answerIndex: answer == null ? -1 : "ABCD".indexOf(answer),
        explanation: question.explanation,
      };
    });
    const score = review.filter((item) => item.answerIndex === item.correctIndex).length;
    await this.learning.createRegionalExamAttempt(student.id, {
      quizId: quiz.id,
      subject: quiz.subject,
      assessment: quiz.title,
      examYear: quiz.examYear,
      score,
      total: review.length,
      answers: answers.map((answer) => ({
        questionId: answer.questionId,
        answerIndex: answer.answer == null ? -1 : "ABCD".indexOf(answer.answer),
      })),
      review,
    });
    return {
      submitted: true,
      sealed: true,
      status: "pending_release" as const,
      message: localizeMessage(
        "REGIONAL_RESULT_SEALED",
        "Your regional exam result has been sealed and is awaiting release.",
        language,
      ),
    };
  }

  async getStudentRegionalResults(uid: string) {
    const student = await this.requireRole(uid, ["Student"]);
    this.quizGrade(student);
    if (student.school !== "MAU Community School") {
      throw new HttpError(403, "STUDENT_SCHOOL_UNSUPPORTED", "Regional results are available only for MAU Community School students.");
    }
    const [publishedResults, attempts] = await Promise.all([
      this.learning.listOfficialRegionalResults(student.id),
      this.learning.listPendingRegionalAttempts(student.id),
    ]);
    const pendingResults = attempts.map((attempt) => ({
      id: attempt.id,
      subject: attempt.subject,
      exam_year: attempt.examYear,
      assessment: attempt.assessment,
      release_status: "pending_release" as const,
      completed_at: attempt.completedAt,
    }));
    const groupedResults: Record<string, typeof publishedResults> = {};
    for (const result of publishedResults) {
      (groupedResults[result.exam_year] ??= []).push(result);
    }
    return {
      publishedResults,
      publishedResultsByExamYear: groupedResults,
      pendingCount: pendingResults.length,
      pendingResults,
    };
  }

  async getParentStudentRegionalResults(uid: string, studentId: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const student = await this.requireLinkedStudent(parent, studentId);
    if (student.school !== "MAU Community School") {
      throw new HttpError(404, "LINKED_STUDENT_NOT_FOUND", "The linked student was not found.");
    }
    return this.learning.listOfficialRegionalResults(student.id);
  }

  async authorizeRegionalResultsAdmin(uid: string) {
    await this.requireRole(uid, ["Admin"]);
  }

  async listAdminRegionalResults(uid: string, filter: RegionalResultFilter) {
    await this.requireRole(uid, ["Admin"]);
    const [pendingAttempts, allPublishedResults] = await Promise.all([
      filter.releaseStatus === "published"
        ? Promise.resolve([])
        : this.learning.listRegionalAttemptRecords({
            ...filter,
            releaseStatus: "pending_release",
          }),
      filter.releaseStatus === "pending_release"
        ? Promise.resolve([])
        : this.learning.listOfficialRegionalResults(),
    ]);
    const selected = allPublishedResults.filter((result) =>
      (!filter.year || result.exam_year === filter.year) &&
      (!filter.subject || result.subject === filter.subject) &&
      (!filter.section || result.section.toLowerCase() === filter.section.toLowerCase()),
    );
    return [...pendingAttempts, ...selected];
  }

  async publishAdminRegionalResults(
    uid: string,
    input: { attemptIds: string[] } | { year: string; subject: string; section?: string },
    language: Language,
  ) {
    const admin = await this.requireRole(uid, ["Admin"]);
    const pending = await this.learning.listRegionalAttemptRecords({
      releaseStatus: "pending_release",
      ...("year" in input ? input : {}),
    });
    const selected = "attemptIds" in input
      ? pending.filter((attempt) => input.attemptIds.includes(attempt.id))
      : pending.filter((attempt) =>
          attempt.exam_year === input.year &&
          attempt.subject === input.subject &&
          (!input.section || attempt.section.toLowerCase() === input.section.toLowerCase()),
        );
    if ("attemptIds" in input && selected.length !== new Set(input.attemptIds).size) {
      throw new HttpError(404, "REGIONAL_ATTEMPT_NOT_FOUND", "One or more pending regional results were not found.");
    }
    const publishedIds = await this.learning.publishRegionalAttemptIds(
      selected.map((attempt) => attempt.id),
      admin.id,
    );
    const publishedIdSet = new Set(publishedIds);
    for (const attempt of selected) {
      if (publishedIdSet.has(attempt.id)) {
        await this.createRegionalResultStudyPlan(
          attempt.student_id,
          attempt.subject,
          attempt.score,
          attempt.total_questions,
          attempt.exam_year,
        );
      }
    }
    return {
      published: publishedIds.length,
      release_status: "published" as const,
      message: localizeMessage(
        "REGIONAL_RESULTS_PUBLISHED",
        "Regional exam results have been published.",
        language,
      ),
    };
  }

  async uploadAdminRegionalResults(
    uid: string,
    input: RegionalResultUploadInput[],
    language: Language,
  ) {
    const admin = await this.requireRole(uid, ["Admin"]);
    const uniqueKeys = new Set<string>();
    const records: Array<RegionalResultUploadInput & {
      studentId: string;
      studentUsername: string;
      rollNo: string | null;
      publishedByAdminId: string;
    }> = [];
    for (const record of input) {
      const identifier = record.student_username ?? record.roll_no!;
      const student = await this.learning.resolveRegionalStudent(identifier);
      if (!student ||
          student.school !== "MAU Community School" ||
          !/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(student.gradeSection ?? "")) {
        throw new HttpError(400, "REGIONAL_STUDENT_INVALID", `The student ${identifier} is not an eligible MAU Community School Grade 8 student.`);
      }
      const key = `${student.id}\u0000${record.exam_year}\u0000${record.subject}`;
      if (uniqueKeys.has(key)) {
        throw new HttpError(400, "REGIONAL_UPLOAD_DUPLICATE", "The upload contains duplicate student/year/subject records.");
      }
      uniqueKeys.add(key);
      records.push({
        ...record,
        studentId: student.id,
        studentUsername: student.username,
        rollNo: student.rollNo,
        publishedByAdminId: admin.id,
      });
    }
    const uploadedRecords = await this.learning.upsertOfficialRegionalResults(records);
    const uploaded = uploadedRecords.length;
    const uploadedKeys = new Set(uploadedRecords.map((record) =>
      `${record.studentId}\u0000${record.examYear}\u0000${record.subject}`,
    ));
    for (const record of records) {
      if (uploadedKeys.has(`${record.studentId}\u0000${record.exam_year}\u0000${record.subject}`)) {
        await this.createRegionalResultStudyPlan(
          record.studentId,
          record.subject,
          record.score,
          record.total_questions,
          record.exam_year,
        );
      }
    }
    return {
      uploaded,
      release_status: "published" as const,
      message: localizeMessage(
        "REGIONAL_RESULTS_UPLOADED",
        "Regional exam results have been uploaded and published.",
        language,
      ),
    };
  }

  private async createRegionalResultStudyPlan(
    studentId: string,
    subject: string,
    score: number,
    totalQuestions: number,
    examYear: string,
  ) {
    const percentage = totalQuestions > 0 ? score * 100 / totalQuestions : 0;
    if (percentage >= 50) return;
    const triggerAssessment = `Regional exam: ${examYear}`;
    const existingPlans = await this.learning.listStudyPlans(studentId);
    if (existingPlans.some((plan) =>
      plan.grade === 8 &&
      plan.subject === subject &&
      plan.triggerAssessment === triggerAssessment,
    )) {
      return;
    }
    await this.createStudyPlanForStudent(studentId, studentId, {
      studentUserId: studentId,
      subject,
      durationDays: percentage < 35 ? 7 : 3,
      weakChapters: ["Regional examination"],
      triggerScore: percentage,
      triggerAssessment,
    });
  }

  async createLearningQuiz(uid: string, input: LearningQuizInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    this.validateLearningQuiz(input);
    for (const question of input.questions ?? []) this.validateQuizQuestion(question);
    if (input.isPublished && (input.questions ?? []).length === 0) {
      throw new HttpError(400, "QUIZ_QUESTIONS_REQUIRED", "Add at least one question before publishing a quiz.");
    }
    const quiz = await this.learning.createQuiz(author.id, input);
    return quiz;
  }

  async updateLearningQuiz(uid: string, id: string, input: Partial<LearningQuizInput>) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = await this.learning.getQuiz(id);
    if (!existing ||
        (author.role !== "Admin" && existing.teacherId !== author.id)) {
      throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
    }
    this.validateLearningQuiz({
      subject: input.subject ?? existing.subject,
      grade: input.grade ?? existing.grade,
      title: input.title ?? existing.title,
      chapter: input.chapter ?? existing.chapter,
      examType: input.examType ?? existing.examType,
      examYear: input.examYear ?? existing.examYear ?? undefined,
      durationMinutes: input.durationMinutes ?? existing.durationMinutes,
      isPublished: input.isPublished ?? existing.isPublished,
    });
    if (input.title !== undefined && !input.title.trim()) {
      throw new HttpError(400, "QUIZ_TITLE_REQUIRED", "Enter a quiz title.");
    }
    if (input.chapter !== undefined && !input.chapter.trim()) {
      throw new HttpError(400, "QUIZ_CHAPTER_REQUIRED", "Enter a quiz chapter.");
    }
    if (input.durationMinutes !== undefined &&
        (!Number.isInteger(input.durationMinutes) || input.durationMinutes < 1 || input.durationMinutes > 180)) {
      throw new HttpError(400, "QUIZ_DURATION_INVALID", "Quiz duration must be from 1 to 180 minutes.");
    }
    if (input.isPublished === true &&
        (await this.learning.listQuizQuestions(id, false)).length === 0) {
      throw new HttpError(400, "QUIZ_QUESTIONS_REQUIRED", "Add at least one question before publishing a quiz.");
    }
    return this.learning.updateQuiz(id, input);
  }

  async deleteLearningQuiz(uid: string, id: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const existing = await this.learning.getQuiz(id);
    this.requireOwnership(author, existing?.teacherId, "QUIZ_NOT_FOUND");
    await this.learning.deleteQuiz(id);
  }

  async listLearningQuizQuestions(uid: string, quizId: string) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Admin"]);
    const quiz = await this.learning.getQuiz(quizId);
    if (!quiz) throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
    if (user.role === "Student") {
      if (!quiz.isPublished) throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
      if (this.quizGrade(user) !== quiz.grade) {
        throw new HttpError(403, "GRADE_ACCESS_DENIED", "This quiz is outside your assigned grade.");
      }
      if (quiz.examMode === "regional_exam") {
        throw new HttpError(403, "EXAM_UNLOCK_REQUIRED", "Regional examination questions require an invigilator PIN and ethics certification.");
      }
    } else if (user.role === "Teacher") {
      this.requireOwnership(user, quiz.teacherId, "QUIZ_NOT_FOUND");
    }
    const questions = await this.learning.listQuizQuestions(
      quizId,
      user.role !== "Student",
    );
    return {
      quiz,
      questions: user.role === "Student"
        ? questions.map((question) => ({
            ...question,
            correctAnswer: null,
            explanation: null,
          }))
        : questions,
    };
  }

  async addLearningQuizQuestion(uid: string, quizId: string, input: QuizQuestionInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const quiz = await this.learning.getQuiz(quizId);
    this.requireOwnership(author, quiz?.teacherId, "QUIZ_NOT_FOUND");
    this.validateQuizQuestion(input);
    return this.learning.createQuizQuestion(quizId, input);
  }

  async updateLearningQuizQuestion(uid: string, quizId: string, questionId: string, input: QuizQuestionInput) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const question = await this.learning.getQuizQuestion(questionId);
    if (!question || question.quizId !== quizId) {
      throw new HttpError(404, "QUIZ_QUESTION_NOT_FOUND", "The requested quiz question was not found.");
    }
    const quiz = await this.learning.getQuiz(quizId);
    this.requireOwnership(author, quiz?.teacherId, "QUIZ_NOT_FOUND");
    this.validateQuizQuestion(input);
    return this.learning.updateQuizQuestion(questionId, input);
  }

  async deleteLearningQuizQuestion(uid: string, quizId: string, questionId: string) {
    const author = await this.requireRole(uid, ["Teacher", "Admin"]);
    const question = await this.learning.getQuizQuestion(questionId);
    if (!question || question.quizId !== quizId) {
      throw new HttpError(404, "QUIZ_QUESTION_NOT_FOUND", "The requested quiz question was not found.");
    }
    const quiz = await this.learning.getQuiz(quizId);
    this.requireOwnership(author, quiz?.teacherId, "QUIZ_NOT_FOUND");
    if (quiz?.isPublished &&
        (await this.learning.listQuizQuestions(quizId, false)).length === 1) {
      await this.learning.updateQuiz(quizId, { isPublished: false });
    }
    await this.learning.deleteQuizQuestion(questionId);
  }

  async submitLearningQuiz(uid: string, quizId: string, answers: QuizResultAnswer[]) {
    const student = await this.requireRole(uid, ["Student"]);
    const quiz = await this.learning.getQuiz(quizId);
    if (!quiz || !quiz.isPublished) {
      throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
    }
    if (this.quizGrade(student) !== quiz.grade) {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "This quiz is outside your assigned grade.");
    }
    if (quiz.examMode === "mock_exam" || quiz.examMode === "regional_exam") {
      throw new HttpError(403, "EXAM_SESSION_REQUIRED", "Submit this paper through the examination portal.");
    }
    return this.recordLearningQuizSubmission(student, quiz, answers);
  }

  private async recordLearningQuizSubmission(
    student: UserProfile,
    quiz: NonNullable<Awaited<ReturnType<LearningRepository["getQuiz"]>>>,
    answers: QuizResultAnswer[],
  ) {
    const questions = await this.learning.listQuizQuestions(quiz.id, true);
    if (questions.length === 0 ||
        questions.length !== answers.length ||
        new Set(answers.map((answer) => answer.questionId)).size !== answers.length ||
        questions.some((question) => !answers.some((answer) => answer.questionId === question.id))) {
      throw new HttpError(400, "QUIZ_ANSWERS_INVALID", "Submit one answer for every question in this quiz.");
    }
    const result = await this.learning.createLearningQuizResult(
      student.id,
      quiz,
      answers,
      questions,
    );
    if (result.percentage >= 50 && this.quizGrade(student) === 8 &&
        student.school === "MAU Community School") {
      await this.completeStudyPlansOnRetake(
        student.id,
        quiz.subject,
        result.percentage,
        quiz.id,
        [quiz.chapter],
      );
    }
    if (result.percentage < 50 && this.quizGrade(student) === 8 &&
        student.school === "MAU Community School") {
      result.studyPlan = await this.createStudyPlanForStudent(student.id, student.id, {
        studentUserId: student.id,
        subject: quiz.subject,
        durationDays: result.percentage < 35 ? 7 : 3,
        weakChapters: [quiz.chapter],
        attachedQuizIds: [quiz.id],
        triggerScore: result.percentage,
        triggerAssessment: quiz.title,
      });
    }
    return result;
  }

  async explainLearningQuizQuestion(
    uid: string,
    questionId: string,
    resultId: string | undefined,
    studentChoice: string,
    attemptId?: string,
    language: Language = "en",
  ) {
    const student = await this.requireRole(uid, ["Student"]);
    let quizId: string | null = null;
    let questionText: string;
    let options: string[];
    let correctAnswerKey: string;
    let submittedChoice: string;
    let subject = "";
    let grade = "";
    let chapter = "";
    if (resultId) {
      const result = await this.learning.getLearningQuizResult(student.id, resultId);
      const review = result?.review.find((item) => item.questionId === questionId);
      if (!result || !review) {
        throw new HttpError(404, "QUIZ_REVIEW_NOT_FOUND", "That question is not in this quiz result.");
      }
      quizId = result.quizId;
      questionText = review.questionText;
      options = review.options;
      correctAnswerKey = review.correctAnswer;
      submittedChoice = review.answer ?? "";
    } else if (attemptId) {
      const attempt = await this.learning.getQuizAttempt(student.id, attemptId);
      const review = attempt?.review.find((item) => item.questionId === questionId);
      if (!attempt || !review) {
        throw new HttpError(404, "QUIZ_REVIEW_NOT_FOUND", "That question is not in this quiz result.");
      }
      quizId = attempt.quizId ?? null;
      questionText = review.prompt;
      options = review.options;
      correctAnswerKey = "ABCD"[review.correctIndex] ?? "";
      submittedChoice =
        review.answerIndex < 0 ? "" : ("ABCD"[review.answerIndex] ?? "");
      subject = review.subject || attempt.subject;
      grade = attempt.grade ? `Grade ${attempt.grade}` : "";
      chapter = review.chapter;
    } else {
      throw new HttpError(404, "QUIZ_REVIEW_NOT_FOUND", "That question is not in this quiz result.");
    }
    if (studentChoice !== submittedChoice) {
      throw new HttpError(400, "STUDENT_CHOICE_MISMATCH", "The selected answer does not match this quiz result.");
    }
    const cached = await this.learning.getCachedQuizExplanation(
      questionId,
      studentChoice,
      language,
    );
    if (cached) {
      return {
        explanation: cached.explanation,
        modelUsed: cached.modelUsed,
        cached: true,
        questionText,
        correctAnswer: options["ABCD".indexOf(correctAnswerKey)],
        studentChoice,
        source: "cached" as const,
      };
    }
    const managedQuestion = resultId
      ? await this.learning.getQuizQuestion(questionId)
      : null;
    const legacyQuestion = resultId
      ? null
      : (await this.learning.getQuestions([questionId]))[0] ?? null;
    const question = managedQuestion ?? legacyQuestion;
    if (!question || (quizId && "quizId" in question && question.quizId !== quizId)) {
      throw new HttpError(404, "QUIZ_QUESTION_NOT_FOUND", "The requested quiz question was not found.");
    }
    const quiz = quizId ? await this.learning.getQuiz(quizId) : null;
    subject = quiz?.subject ?? subject;
    grade = quiz
      ? `Grade ${quiz.grade}`
      : grade || ("grade" in question ? question.grade : "");
    chapter = quiz?.chapter ??
      chapter ??
      ("chapter" in question ? question.chapter : "");
    if ("questionText" in question) {
      questionText = question.questionText;
      options = question.options;
      correctAnswerKey = question.correctAnswer ?? correctAnswerKey;
    } else {
      questionText = question.prompt;
      options = question.options;
      correctAnswerKey = "ABCD"[question.correctIndex ?? -1] ?? correctAnswerKey;
      subject = question.subject || subject;
    }
    if (!this.explanations) {
      throw new HttpError(
        503,
        "AI_UNAVAILABLE",
        "Check Internet Connection or configure GROQ_API_KEY in backend/.env.",
      );
    }
    const explanation = await this.explanations.explain({
      grade,
      subject,
      chapter,
      question: questionText,
      options,
      correctAnswer: options["ABCD".indexOf(correctAnswerKey)],
      studentAnswer: studentChoice
        ? options["ABCD".indexOf(studentChoice)]
        : "No answer",
      language,
    });
    await this.learning.cacheQuizExplanation(
      questionId,
      studentChoice,
      explanation,
      this.explanations.modelUsed ?? "groq",
      language,
    );
    return {
      explanation,
      modelUsed: this.explanations.modelUsed ?? "groq",
      cached: false,
      questionText,
      correctAnswer: options["ABCD".indexOf(correctAnswerKey)],
      studentChoice,
      source: "groq" as const,
    };
  }

  async submitQuiz(uid: string, input: QuizAttemptInput) {
    const student = await this.requireRole(uid, ["Student"]);
    const assignedGrade = this.assignedGrade(student);
    this.validateGrade8Subject(input.subject, student.grade_section ?? "");
    const answers = [...input.answers].sort((a, b) => a.questionId.localeCompare(b.questionId));
    const questions = await this.learning.getQuestions(answers.map((answer) => answer.questionId));
    if (questions.length !== answers.length ||
        questions.some((question) =>
          question.subject !== input.subject ||
          this.normalizeGrade(question.grade) !== assignedGrade
        )) {
      throw new HttpError(400, "QUIZ_QUESTIONS_INVALID", "The quiz questions are unavailable for your assigned grade.");
    }
    const attempt = await this.learning.createQuizAttempt(student.id, input, questions);
    let studyPlan = null;
    const chapters = [...new Set(attempt.review
      .filter((answer) => answer.answerIndex !== answer.correctIndex)
      .map((answer) => answer.chapter))];
    if (attempt.percentage >= 50) {
      await this.completeStudyPlansOnRetake(
        student.id,
        input.subject,
        attempt.percentage,
        null,
        chapters,
      );
    }
    if (attempt.percentage < 50) {
      if (chapters.length > 0) {
        studyPlan = await this.createStudyPlanForStudent(student.id, student.id, {
          studentUserId: student.id,
          subject: input.subject,
          durationDays: attempt.percentage < 35 ? 7 : 3,
          weakChapters: chapters,
          triggerScore: attempt.percentage,
          triggerAssessment: attempt.assessment,
        });
      }
    }
    return { attempt, studyPlan };
  }

  private async completeStudyPlansOnRetake(
    studentId: string,
    subject: string,
    percentage: number,
    quizId: string | null,
    chapters: string[],
  ) {
    if (percentage < 50) return;
    const normalizedChapters = new Set(chapters.map((chapter) => chapter.trim().toLowerCase()));
    const plans = await this.learning.listStudyPlans(studentId);
    const activePlans = plans.filter((plan) =>
      plan.grade === 8 &&
      plan.subject === subject &&
      plan.completedDays.length < plan.durationDays,
    );
    const matchingPlans = activePlans.filter((plan) => {
      const linkedQuiz = quizId !== null && plan.attachedQuizIds.includes(quizId);
      const linkedChapter = plan.weakChapters.some((chapter) =>
        normalizedChapters.has(chapter.trim().toLowerCase()),
      );
      return linkedQuiz || linkedChapter;
    });
    const plansToComplete = matchingPlans.length > 0
      ? matchingPlans
      : quizId === null
        ? activePlans.slice(0, 1)
        : [];
    for (const plan of plansToComplete) {
      await this.learning.updateStudyPlanProgress(
        studentId,
        plan.id,
        { completedDays: Array.from({ length: plan.durationDays }, (_, index) => index + 1) },
      );
    }
  }

  async listAttempts(uid: string) {
    const student = await this.requireRole(uid, ["Student"]);
    return this.learning.listQuizAttempts(student.id);
  }

  async listStudyPlans(uid: string) {
    const user = await this.requireRole(uid, ["Student", "Teacher", "Parent"]);
    if (user.role === "Student") return this.learning.listStudyPlans(user.id);
    if (user.role === "Teacher") {
      return this.learning.listTeacherStudyPlans(user.id);
    }
    return (await this.getParentDashboard(uid)).studyPlans;
  }

  async getTeacherStudyPlanQueue(
    uid: string,
  ): Promise<TeacherStudyPlanQueueItem[]> {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const students = (await this.admin.listUsers({ role: "Student" })).filter(
      (student) =>
        student.status === "Active" &&
        student.school === teacher.school &&
        supportedGradeSection(student.grade_section) === 8,
    );
    const queue = (await Promise.all(students.map(async (student) => {
      const [attempts, plans] = await Promise.all([
        this.learning.listQuizAttempts(student.id),
        this.learning.listStudyPlans(student.id),
      ]);
      const grade = supportedGradeSection(student.grade_section)!;
      return attempts.flatMap((attempt) => {
        if (attempt.percentage >= 50) return [];
        const weakChapter =
          attempt.review.find((item) => item.answerIndex !== item.correctIndex)?.chapter ??
          attempt.chapter ??
          attempt.assessment;
        const planExists = plans.some((plan) =>
          plan.subject === attempt.subject &&
          plan.weakChapters.includes(weakChapter),
        );
        return [{
          studentUserId: student.id,
          username: student.username,
          fullName: student.full_name,
          gradeSection: student.grade_section ?? "",
          grade,
          subject: attempt.subject,
          assessment: attempt.assessment,
          examType: attempt.examType ?? "CHAPTER_QUIZ",
          score: attempt.score,
          total: attempt.total,
          percentage: attempt.percentage,
          weakChapter,
          studyPlanExists: planExists,
        }];
      });
    }))).flat();
    return queue.sort((left, right) => left.percentage - right.percentage);
  }

  async requestParentLink(uid: string, studentUsername: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const student = await this.users.findStudentByUsername(studentUsername);
    if (!student ||
        student.school !== parent.school ||
        (student.status !== undefined && student.status !== "Active")) {
      throw new HttpError(404, "STUDENT_USERNAME_NOT_FOUND", "Student Username not found");
    }
    const profile = await this.users.findById(student.id);
    if (!profile || profile.role !== "Student") {
      throw new HttpError(404, "STUDENT_USERNAME_NOT_FOUND", "Student Username not found");
    }
    this.quizGrade(profile);
    return this.admin.createParentStudentLink(parent.id, student.id);
  }

  async getParentChildren(uid: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const [links, students, settings] = await Promise.all([
      this.admin.listParentStudentLinks(),
      this.admin.listUsers({ role: "Student", status: "Active" }),
      this.admin.getSettings(),
    ]);
    const ownLinks = links.filter((link) => link.parent_user_id === parent.id);
    const studentsById = new Map(students.map((student) => [student.id, student]));
    const activeChildren: ParentChildSummary[] = [];
    for (const link of ownLinks) {
      if (link.status !== "Active" || !link.student_user_id) continue;
      const student = studentsById.get(link.student_user_id);
      if (!student || student.school !== parent.school) continue;
      const grade = Number(student.grade_section?.match(/\d+/)?.[0]);
      if (grade !== 8) continue;
      const profile = await this.users.findById(student.id);
      if (!profile || profile.role !== "Student") continue;
      const attempts = await this.learning.listQuizAttempts(student.id);
      const atRiskCount = attempts.filter(
        (attempt) => attempt.percentage < settings.atRiskThreshold,
      ).length;
      const average = attempts.length === 0
        ? null
        : attempts.reduce((sum, attempt) => sum + attempt.percentage, 0) / attempts.length;
      activeChildren.push({
        studentId: student.id,
        username: student.username,
        fullName: student.full_name,
        school: student.school,
        gradeSection: student.grade_section,
        gender: student.gender,
        atRiskCount,
        overallAverage: average === null ? null : Math.round(average * 10) / 10,
        attemptsCount: attempts.length,
      });
    }
    const linkRequests: ParentLinkRequestSummary[] = ownLinks
      .filter((link) => link.status !== "Active")
      .map((link) => ({
        studentUsername: link.student_username,
        studentFullName: link.student_full_name,
        status: link.status === "Pending" ? "Pending" : "Rejected",
        createdAt: link.created_at,
      }));
    return {
      children: activeChildren,
      linkRequests,
      atRiskThreshold: settings.atRiskThreshold,
    };
  }

  async getParentChildProgress(uid: string, studentId: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const student = await this.requireLinkedStudent(parent, studentId);
    const grade = Number(student.grade_section?.match(/\d+/)?.[0]);
    const [attempts, performance, studyPlans, settings, regionalResults] = await Promise.all([
      this.learning.listQuizAttempts(student.id),
      this.learning.listStudentChapterPerformance(student.id),
      this.learning.listStudyPlans(student.id),
      this.admin.getSettings(),
      this.learning.listOfficialRegionalResults(student.id),
    ]);
    const regionalAttempts = regionalResults.map((result): QuizAttempt => ({
      id: result.id,
      studentUserId: result.student_id,
      subject: result.subject,
      assessment: `Regional examination - ${result.exam_year}`,
      score: result.score,
      total: result.total_questions,
      percentage: result.percentage,
      answers: [],
      review: [],
      completedAt: result.published_at,
      chapter: "Regional examination",
      examType: "PAST_EXAM",
      examYear: result.exam_year,
      grade: 8,
      examMode: "regional_exam",
      releaseStatus: "published",
      publishedAt: result.published_at,
      publishedByAdminId: result.published_by_admin_id,
    }));
    const visibleAttempts = [...new Map(
      [...attempts, ...regionalAttempts].map((attempt) => [attempt.id, attempt]),
    ).values()];
    const [materials, videos] = await Promise.all([
      this.learning.listMaterials({ grade: `Grade ${grade}` }),
      this.learning.listVideos({ grade: 8 }),
    ]);
    const materialIds = new Set(studyPlans.flatMap((plan) => plan.attachedMaterialIds));
    const videoIds = new Set(studyPlans.flatMap((plan) => plan.attachedVideoIds));
    return {
      child: {
        studentId: student.id,
        username: student.username,
        fullName: student.full_name,
        school: student.school,
        gradeSection: student.grade_section,
        gender: student.gender,
      },
      atRiskThreshold: settings.atRiskThreshold,
      attempts: visibleAttempts,
      performance,
      studyPlans,
      attachedResources: [
        ...materials.filter((item) => materialIds.has(item.id)).map((item) => ({
          id: item.id,
          title: item.title,
          kind: item.type,
          subject: item.subject,
          chapter: item.chapter,
        })),
        ...videos.filter((item) => videoIds.has(item.id)).map((item) => ({
          id: item.id,
          title: item.title,
          kind: "YouTube Video",
          subject: item.subject,
          chapter: item.chapter,
        })),
      ],
    };
  }

  async getParentChildStudyPlans(uid: string, studentId: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const student = await this.requireLinkedStudent(parent, studentId);
    return this.learning.listStudyPlans(student.id);
  }

  private async requireLinkedStudent(parent: UserProfile, studentId: string) {
    const link = (await this.admin.listParentStudentLinks()).find(
      (item) =>
        item.parent_user_id === parent.id &&
        item.student_user_id === studentId &&
        item.status === "Active",
    );
    if (!link) {
      throw new HttpError(
        403,
        "PARENT_STUDENT_LINK_REQUIRED",
        "A parent can only view progress for an actively linked student.",
      );
    }
    const student = (await this.admin.listUsers({ role: "Student", status: "Active" }))
      .find((item) => item.id === studentId);
    if (!student || student.school !== parent.school) {
      throw new HttpError(404, "LINKED_STUDENT_NOT_FOUND", "The linked student was not found.");
    }
    const grade = Number(student.grade_section?.match(/\d+/)?.[0]);
    if (grade !== 8) {
      throw new HttpError(404, "LINKED_STUDENT_NOT_FOUND", "The linked student was not found.");
    }
    return student;
  }

  async createStudyPlan(uid: string, input: StudyPlanInput) {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const student = await this.users.findById(input.studentUserId);
    if (!student || student.role !== "Student" || student.status !== "Active") {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "An active student account is required.");
    }
    if (student.school !== teacher.school) {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "An active student account is required.");
    }
    const grade = this.quizGrade(student);
    if (grade !== 8 || student.school !== "MAU Community School") {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "Study plans are available for Grade 8 students at MAU Community School.");
    }
    if (input.grade !== undefined && input.grade !== grade) {
      throw new HttpError(400, "STUDY_PLAN_GRADE_MISMATCH", "Study plan grade must match the student's assigned grade.");
    }
    this.validateGrade8Subject(input.subject, `Grade ${grade}`);
    return this.createStudyPlanForStudent(teacher.id, student.id, {
      ...input,
      grade,
      teacherId: teacher.id,
    });
  }

  async updateStudyPlan(uid: string, planId: string, input: StudyPlanInput) {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const existing = await this.learning.getStudyPlan(planId);
    if (!existing || existing.teacherId !== teacher.id) {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    const student = await this.users.findById(input.studentUserId);
    if (!student || student.role !== "Student" ||
        student.status !== "Active" || student.school !== teacher.school) {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "An active student account is required.");
    }
    const grade = this.quizGrade(student);
    if (grade !== 8 || student.school !== "MAU Community School") {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    if (input.grade !== undefined && input.grade !== grade) {
      throw new HttpError(400, "STUDY_PLAN_GRADE_MISMATCH", "Study plan grade must match the student's assigned grade.");
    }
    this.validateGrade8Subject(input.subject, `Grade ${grade}`);
    return this.learning.updateStudyPlan(teacher.id, planId, {
      ...input,
      grade,
      teacherId: teacher.id,
    });
  }

  async deleteStudyPlan(uid: string, planId: string) {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const plan = await this.learning.getStudyPlan(planId);
    if (!plan || plan.teacherId !== teacher.id) {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    await this.learning.deleteStudyPlan(teacher.id, planId);
  }

  async updateStudyPlanProgress(
    uid: string,
    planId: string,
    completedDays: number[],
  ) {
    const student = await this.requireRole(uid, ["Student"]);
    const plan = await this.learning.getStudyPlan(planId);
    if (!plan || plan.studentUserId !== student.id) {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    if (completedDays.some(
      (day) => !Number.isInteger(day) || day < 1 || day > plan.durationDays,
    )) {
      throw new HttpError(400, "STUDY_PLAN_DAY_INVALID", "A completed day is outside this plan.");
    }
    return this.learning.updateStudyPlanProgress(
      student.id,
      planId,
      { completedDays: [...new Set(completedDays)] },
    );
  }

  async getParentDashboard(uid: string) {
    const parent = await this.requireRole(uid, ["Parent"]);
    const [dashboard, settings] = await Promise.all([
      this.learning.getParentDashboard(parent.id),
      this.admin.getSettings(),
    ]);
    return { ...dashboard, atRiskThreshold: settings.atRiskThreshold };
  }

  async getTeacherPerformance(uid: string) {
    await this.requireRole(uid, ["Teacher", "Admin"]);
    const [students, scores, settings] = await Promise.all([
      this.admin.listUsers({ role: "Student" }),
      this.admin.getScores(),
      this.admin.getSettings(),
    ]);
    return students.map((student) => {
      const ownScores = scores.filter((score) => score.student_user_id === student.id);
      const average = ownScores.length === 0
        ? null
        : ownScores.reduce((sum, score) => sum + score.percentage, 0) / ownScores.length;
      return {
        studentUserId: student.id,
        username: student.username,
        fullName: student.full_name,
        gradeSection: student.grade_section,
        averageScore: average === null ? null : Math.round(average * 10) / 10,
        atRisk: average !== null && average < settings.atRiskThreshold,
        scores: ownScores,
      };
    });
  }

  async getTeacherStudents(uid: string): Promise<TeacherStudentSummary[]> {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    return this.listTeacherStudentsForSchool(teacher);
  }

  async getTeacherContributionSummary(
    uid: string,
  ): Promise<TeacherContributionSummary> {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    return this.learning.getTeacherContributionSummary(teacher.id);
  }

  async getTeacherStudentPerformance(
    uid: string,
    studentUserId: string,
  ): Promise<TeacherStudentDetail> {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const account = (await this.admin.listUsers({ role: "Student" })).find(
      (item) =>
        item.id === studentUserId &&
        item.status === "Active" &&
        item.school === teacher.school &&
        supportedGradeSection(item.grade_section) !== null,
    );
    if (!account) {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "An active Grade 8 student at your school was not found.");
    }

    const [attempts, performance, studyPlans] = await Promise.all([
      this.learning.listQuizAttempts(studentUserId),
      this.learning.listStudentChapterPerformance(studentUserId),
      this.learning.listStudyPlans(studentUserId),
    ]);
    const student = await this.teacherStudentSummary(account, attempts);
    return { student, attempts, performance, studyPlans };
  }

  private async listTeacherStudentsForSchool(
    teacher: UserProfile,
  ): Promise<TeacherStudentSummary[]> {
    const accounts = (await this.admin.listUsers({ role: "Student" }))
      .filter((account) =>
        account.status === "Active" &&
        account.school === teacher.school &&
        supportedGradeSection(account.grade_section) !== null,
      );
    return Promise.all(accounts.map((account) => this.teacherStudentSummary(account)));
  }

  private async teacherStudentSummary(
    account: AdminUser,
    studentAttempts?: QuizAttempt[],
  ): Promise<TeacherStudentSummary> {
    const attempts = studentAttempts ??
      await this.learning.listQuizAttempts(account.id);
    const average = attempts.length === 0
      ? null
      : attempts.reduce((sum, attempt) => sum + attempt.percentage, 0) /
        attempts.length;
    return {
      studentUserId: account.id,
      username: account.username,
      fullName: account.full_name,
      school: account.school,
      gradeSection: account.grade_section ?? "",
      gender: account.gender,
      averageScore: average === null ? null : Math.round(average * 10) / 10,
      attemptsCount: attempts.length,
      atRisk: average !== null && average < 50,
    };
  }

  async getTeacherAnalytics(
    uid: string,
    filter: TeacherAnalyticsFilter,
  ): Promise<TeacherAnalyticsReport> {
    const teacher = await this.requireRole(uid, ["Teacher"]);
    const accounts = (await this.admin.listUsers({ role: "Student" })).filter(
      (account) => {
        const grade = supportedGradeSection(account.grade_section);
        return account.status === "Active" &&
          account.school === teacher.school &&
          grade !== null &&
          (filter.grade === undefined || grade === filter.grade);
      },
    );
    const records = await Promise.all(accounts.map(async (account) => {
      const [attempts, performance, studyPlans] = await Promise.all([
        this.learning.listQuizAttempts(account.id),
        this.learning.listStudentChapterPerformance(account.id),
        this.learning.listStudyPlans(account.id),
      ]);
      const grade = supportedGradeSection(account.grade_section)!;
      const matches = (subject: string, examType?: "CHAPTER_QUIZ" | "PAST_EXAM") =>
        (!filter.subject || subject === filter.subject) &&
        (!filter.assessmentType ||
          (filter.assessmentType === "PAST_EXAMS"
            ? examType === "PAST_EXAM"
            : examType !== "PAST_EXAM"));
      return {
        account,
        grade,
        attempts: attempts.filter((attempt) =>
          matches(attempt.subject, attempt.examType),
        ),
        performance: performance.filter((row) =>
          matches(row.subject, row.examType),
        ),
        studyPlans,
      };
    }));

    const attempts = records.flatMap((record) =>
      record.attempts.map((attempt) => ({
        account: record.account,
        grade: record.grade,
        attempt,
        studyPlans: record.studyPlans,
      })),
    );
    const resultsByStudent = new Map<string, typeof attempts>();
    for (const result of attempts) {
      const rows = resultsByStudent.get(result.account.id) ?? [];
      rows.push(result);
      resultsByStudent.set(result.account.id, rows);
    }

    const topPerformers = [...resultsByStudent.entries()]
      .map(([studentUserId, results]) => {
        const average =
          results.reduce((sum, result) => sum + result.attempt.percentage, 0) /
          results.length;
        const account = results[0].account;
        return {
          studentUserId,
          username: account.username,
          fullName: account.full_name,
          gradeSection: account.grade_section ?? "",
          averageScore: Math.round(average * 10) / 10,
          attemptsCount: results.length,
        };
      })
      .filter((student) => student.averageScore >= 80)
      .sort((left, right) => right.averageScore - left.averageScore);

    const atRiskStudents: TeacherAnalyticsAtRiskStudent[] = [];
    for (const results of resultsByStudent.values()) {
      const average =
        results.reduce((sum, result) => sum + result.attempt.percentage, 0) /
        results.length;
      if (average >= 50) continue;
      const weakResult = [...results]
        .sort((left, right) => left.attempt.percentage - right.attempt.percentage)[0];
      const { attempt, account } = weakResult;
      const weakChapter =
        attempt.review.find((item) => item.answerIndex !== item.correctIndex)?.chapter ??
        attempt.chapter ??
        attempt.assessment;
      const planExists = weakResult.studyPlans.some((plan) =>
        plan.subject === attempt.subject &&
        plan.weakChapters.includes(weakChapter),
      );
      atRiskStudents.push({
        studentUserId: account.id,
        username: account.username,
        fullName: account.full_name,
        gradeSection: account.grade_section ?? "",
        subject: attempt.subject,
        assessment: attempt.assessment,
        examType: attempt.examType ?? "CHAPTER_QUIZ",
        score: attempt.score,
        total: attempt.total,
        percentage: attempt.percentage,
        weakChapter,
        studyPlanExists: planExists,
      });
    }
    atRiskStudents.sort((left, right) => left.percentage - right.percentage);

    const chapterScores = new Map<string, {
      subject: string;
      chapter: string;
      weightedScore: number;
      attempts: number;
    }>();
    const performanceKeys = new Set<string>();
    for (const record of records) {
      for (const row of record.performance) {
        const key = `${record.account.id}|${row.subject}|${row.chapter}|${row.examType ?? "CHAPTER_QUIZ"}`;
        performanceKeys.add(key);
        const groupKey = `${row.subject}|${row.chapter}`;
        const group = chapterScores.get(groupKey) ?? {
          subject: row.subject,
          chapter: row.chapter,
          weightedScore: 0,
          attempts: 0,
        };
        group.weightedScore += row.percentage * Math.max(row.attempts, 1);
        group.attempts += Math.max(row.attempts, 1);
        chapterScores.set(groupKey, group);
      }
    }
    for (const result of attempts) {
      const { attempt, account } = result;
      const chapters = new Set([
        ...attempt.review.map((item) => item.chapter.trim()).filter(Boolean),
        attempt.chapter?.trim() ?? "",
      ].filter(Boolean));
      for (const chapter of chapters) {
        const examType = attempt.examType ?? "CHAPTER_QUIZ";
        const performanceKey = `${account.id}|${attempt.subject}|${chapter}|${examType}`;
        if (performanceKeys.has(performanceKey)) continue;
        const groupKey = `${attempt.subject}|${chapter}`;
        const group = chapterScores.get(groupKey) ?? {
          subject: attempt.subject,
          chapter,
          weightedScore: 0,
          attempts: 0,
        };
        group.weightedScore += attempt.percentage;
        group.attempts++;
        chapterScores.set(groupKey, group);
      }
    }
    const chapterBreakdown = [...chapterScores.values()]
      .map((group) => ({
        subject: group.subject,
        chapter: group.chapter,
        averagePercentage: Math.round(
          (group.weightedScore / group.attempts) * 10,
        ) / 10,
        attempts: group.attempts,
      }))
      .sort((left, right) => left.averagePercentage - right.averagePercentage);

    const excellentCount = attempts.filter((item) => item.attempt.percentage >= 80).length;
    const goodCount = attempts.filter((item) =>
      item.attempt.percentage >= 50 && item.attempt.percentage < 80,
    ).length;
    const atRiskCount = attempts.filter((item) => item.attempt.percentage < 50).length;
    const totalAttempts = attempts.length;
    const bucket = (count: number) => ({
      count,
      percentage: totalAttempts === 0
        ? 0
        : Math.round((count / totalAttempts) * 1000) / 10,
    });
    return {
      classAverage: totalAttempts === 0
        ? null
        : Math.round(
            (attempts.reduce((sum, item) => sum + item.attempt.percentage, 0) /
              totalAttempts) * 10,
          ) / 10,
      totalAttempts,
      topPerformers,
      atRiskStudents,
      masteryDistribution: {
        excellent: bucket(excellentCount),
        good: bucket(goodCount),
        atRisk: bucket(atRiskCount),
      },
      chapterBreakdown,
    };
  }

  async explainMissedQuestion(
    uid: string,
    attemptId: string,
    questionId: string,
    studentChoice?: string,
    language: Language = "en",
  ) {
    const student = await this.requireRole(uid, ["Student"]);
    const attempt = await this.learning.getQuizAttempt(student.id, attemptId);
    const review = attempt?.review.find((item) => item.questionId === questionId);
    if (!attempt || !review) {
      throw new HttpError(404, "QUIZ_REVIEW_NOT_FOUND", "That question is not in this quiz result.");
    }
    const submittedChoice =
      review.answerIndex < 0 ? "" : ("ABCD"[review.answerIndex] ?? "");
    return this.explainLearningQuizQuestion(
      uid,
      questionId,
      undefined,
      studentChoice ?? submittedChoice,
      attemptId,
      language,
    );
  }

  private async createStudyPlanForStudent(
    authorId: string,
    studentUserId: string,
    input: StudyPlanInput,
  ) {
    const weakChapters = [...new Set(input.weakChapters.map((chapter) => chapter.trim()))];
    if (weakChapters.length === 0) {
      throw new HttpError(400, "WEAK_CHAPTER_REQUIRED", "Select at least one chapter for the study plan.");
    }
    const student = await this.users.findById(studentUserId);
    if (!student || student.role !== "Student" || student.status !== "Active") {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "An active student account is required.");
    }
    const grade = this.quizGrade(student);
    if (grade !== 8 || student.school !== "MAU Community School") {
      throw new HttpError(404, "STUDENT_NOT_FOUND", "Study plans are available for Grade 8 students at MAU Community School.");
    }
    let attachedMaterialIds = input.attachedMaterialIds ?? [];
    let attachedVideoIds = input.attachedVideoIds ?? [];
    let translatedChapters = weakChapters;
    if (authorId === studentUserId) {
      const [materials, videos] = await Promise.all([
        this.learning.listMaterials({
          subject: input.subject,
          grade: "Grade 8",
        }),
        this.learning.listVideos({ subject: input.subject, grade: 8 }),
      ]);
      const weakChapterKeys = new Set(
        weakChapters.map((chapter) => chapter.toLowerCase()),
      );
      const chapterTranslations = new Map<string, string>();
      for (const resource of [...materials, ...videos]) {
        const translation = resource.chapterAm?.trim();
        if (translation) {
          chapterTranslations.set(resource.chapter.toLowerCase(), translation);
        }
      }
      translatedChapters = weakChapters.map((chapter) =>
        chapterTranslations.get(chapter.toLowerCase()) ?? chapter,
      );
      attachedMaterialIds = [
        ...new Set([
          ...attachedMaterialIds,
          ...materials
            .filter((material) =>
              material.isPublished !== false &&
              material.type !== "Past Exam" &&
              material.type !== "YouTube Lesson" &&
              weakChapterKeys.has(material.chapter.toLowerCase()),
            )
            .map((material) => material.id),
        ]),
      ];
      attachedVideoIds = [
        ...new Set([
          ...attachedVideoIds,
          ...videos
            .filter((video) => weakChapterKeys.has(video.chapter.toLowerCase()))
            .map((video) => video.id),
        ]),
      ];
    }
    return this.learning.createStudyPlan(authorId, {
      ...input,
      studentUserId,
      weakChapters,
      grade,
      weakTopic: input.weakTopic ?? weakChapters.join(", "),
      weakTopicAmharic: input.weakTopicAmharic ??
        (authorId === studentUserId ? translatedChapters.join(", ") : undefined),
      guidanceAmharic: input.guidanceAmharic ??
        (authorId === studentUserId
          ? "በየቀኑ የተመደቡትን ተግባራት ይከተሉ፤ ከጨረሱ በኋላ የእድገት ሁኔታዎን ያዘምኑ።"
          : undefined),
      daysAmharic: input.daysAmharic ??
        (authorId === studentUserId && !input.roadmapContent
          ? generatedAmharicPlanDays(input.durationDays, translatedChapters)
          : undefined),
      attachedMaterialIds,
      attachedVideoIds,
      teacherId: input.teacherId ?? null,
    });
  }

  private validateVideo(input: LearningVideoInput) {
    if (!GRADE_8_SUBJECTS.includes(input.subject.trim() as typeof GRADE_8_SUBJECTS[number])) {
      throw new HttpError(400, "INVALID_VIDEO_SUBJECT", "Choose one of the six SAAMEP subjects.");
    }
    if (input.grade !== 8) {
      throw new HttpError(400, "INVALID_VIDEO_GRADE", "Video grade must be 8.");
    }
    if (!extractYouTubeVideoId(input.videoUrl)) {
      throw new HttpError(400, "INVALID_YOUTUBE_URL", "Invalid URL Format");
    }
  }

  private validateMaterial(input: LearningMaterialInput) {
    this.validateGrade8Subject(input.subject, input.grade);
    if (input.type === "Past Exam") {
      const grade = this.normalizeGrade(input.grade);
      if (grade !== "grade 8") {
        throw new HttpError(400, "INVALID_PAST_EXAM_GRADE", "Past Exam grade must be 8.");
      }

      if (!SAAMEP_PAST_EXAM_YEARS.includes(
        (input.examYear ?? input.chapter).trim() as typeof SAAMEP_PAST_EXAM_YEARS[number],
      )) {
        throw new HttpError(400, "INVALID_EXAM_YEAR", "Choose an exam year from 2015 E.C. through 2019 E.C.");
      }
    }
    if (
      ["Textbook", "Reference Book"].includes(input.type) &&
      !input.filePath &&
      !input.fileUrl &&
      !input.content
    ) {
      throw new HttpError(400, "MATERIAL_CONTENT_REQUIRED", "Upload a book file or provide a Book PDF / Google Drive link.");
    }
    if (input.videoUrl && !this.isYouTubeUrl(input.videoUrl)) {
      throw new HttpError(400, "INVALID_YOUTUBE_URL", "Use a valid YouTube video or short URL.");
    }
    if (input.type === "YouTube Lesson" && !input.videoUrl) {
      throw new HttpError(400, "VIDEO_URL_REQUIRED", "A YouTube URL is required for video lessons.");
    }
    if (input.type === "PDF Notes" && !input.filePath && !input.content) {
      throw new HttpError(400, "MATERIAL_CONTENT_REQUIRED", "Add a PDF file or study-note text.");
    }
  }

  private validateFileOwnership(input: LearningMaterialInput, author: UserProfile) {
    const ownedUpload = input.filePath?.startsWith(`${author.id}/`) ||
      input.filePath?.startsWith(`local/${author.id}/`) ||
      input.filePath?.startsWith(`materials/${author.id}/`);
    if (input.filePath && !/^https?:\/\//i.test(input.filePath) &&
        author.role !== "Admin" && !ownedUpload) {
      throw new HttpError(400, "INVALID_FILE_PATH", "Choose a PDF uploaded by this account.");
    }

  }

  private validateQuestion(input: LearningQuestionInput) {
    this.validateGrade8Subject(input.subject, input.grade);
    if (input.correctIndex >= input.options.length) {
      throw new HttpError(400, "INVALID_ANSWER_KEY", "Select a correct answer from the available options.");
    }
  }

  private validateLearningQuiz(input: LearningQuizInput) {
    if (!GRADE_8_SUBJECTS.some((subject) => subject === input.subject.trim())) {
      throw new HttpError(400, "INVALID_QUIZ_SUBJECT", "Choose one of the six SAAMEP subjects.");
    }
    if (input.grade !== 8) {
      throw new HttpError(400, "INVALID_QUIZ_GRADE", "Quiz grade must be 8.");
    }
    if (!input.title.trim()) {
      throw new HttpError(400, "QUIZ_TITLE_REQUIRED", "Enter a quiz title.");
    }
    if (!input.chapter.trim()) {
      throw new HttpError(400, "QUIZ_CHAPTER_REQUIRED", "Enter a quiz chapter.");
    }
    if (input.examType === "PAST_EXAM" &&
        !SAAMEP_PAST_EXAM_YEARS.includes(
          input.examYear?.trim() as typeof SAAMEP_PAST_EXAM_YEARS[number],
        )) {
      throw new HttpError(400, "INVALID_EXAM_YEAR", "Choose an exam year from 2015 E.C. through 2019 E.C.");
    }
    if (!Number.isInteger(input.durationMinutes) ||
        input.durationMinutes < 1 || input.durationMinutes > 180) {
      throw new HttpError(400, "QUIZ_DURATION_INVALID", "Quiz duration must be from 1 to 180 minutes.");
    }
  }

  private validateQuizQuestion(input: QuizQuestionInput) {
    if (!input.questionText.trim() || input.options.length !== 4 ||
        input.options.some((option) => !option.trim()) ||
        !(["A", "B", "C", "D"] as QuizAnswerKey[]).includes(input.correctAnswer)) {
      throw new HttpError(400, "VALIDATION_ERROR", "Please fill all required fields.");
    }
  }

  private quizGrade(student: UserProfile): 8 {
    const grade = Number(this.assignedGrade(student).match(/\d+/)?.[0]);
    if (grade !== 8) {
      throw new HttpError(403, "STUDENT_GRADE_UNSUPPORTED", "Student access is limited to Grade 8.");
    }
    return 8;
  }

  private createExamSessionToken(studentId: string, examId: string): string {
      const payload = Buffer.from(JSON.stringify({
        studentId,
        examId,
        expiresAt: Date.now() + 2 * 60 * 60 * 1000,
      })).toString("base64url");
      const signature = createHmac(
        "sha256",
        process.env.SAAMEP_EXAM_SESSION_SECRET?.trim() ||
          process.env.SUPABASE_SERVICE_ROLE_KEY ||
          "saamep-local-exam-session",
      ).update(payload).digest("base64url");
      return `${payload}.${signature}`;
    }

  private verifyExamSessionToken(
    token: string,
    studentId: string,
    examId: string,
  ): boolean {
      const [payload, signature, extra] = token.split(".");
      if (!payload || !signature || extra) return false;
      const expected = createHmac(
        "sha256",
        process.env.SAAMEP_EXAM_SESSION_SECRET?.trim() ||
          process.env.SUPABASE_SERVICE_ROLE_KEY ||
          "saamep-local-exam-session",
      ).update(payload).digest("base64url");
      if (!secureStringEquals(signature, expected)) return false;
      try {
        const claims = JSON.parse(Buffer.from(payload, "base64url").toString("utf8")) as {
          studentId?: unknown;
          examId?: unknown;
          expiresAt?: unknown;
        };
        return claims.studentId === studentId &&
          claims.examId === examId &&
          typeof claims.expiresAt === "number" &&
          claims.expiresAt > Date.now();
      } catch (error) {
        if (error instanceof SyntaxError) return false;
        throw error;
      }
  }

  private isYouTubeUrl(value: string) {
    return extractYouTubeVideoId(value) !== null;
  }

  private async requireRole(uid: string, roles: UserProfile["role"][]) {
    const user = await this.users.findByFirebaseUid(uid);
    if (!user || user.status !== "Active" || !roles.includes(user.role)) {
      throw new HttpError(403, "ACCESS_DENIED", "An active account with the required role is needed.");
    }
    if (user.role === "Student" &&
        !/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(user.grade_section ?? "")) {
      throw new HttpError(403, "STUDENT_GRADE_UNSUPPORTED", "Student access is limited to Grade 8.");
    }
    return user;
  }

  private gradeRestrictedFilter(
    student: UserProfile,
    filter: LearningFilter,
  ): LearningFilter {
    const grade = this.assignedGrade(student);
    if (filter.grade && this.normalizeGrade(filter.grade) !== grade) {
      throw new HttpError(
        403,
        "GRADE_ACCESS_DENIED",
        "Students can only access learning content for their administrator-assigned grade.",
      );
    }

    return { ...filter, grade };
  }

  private grade8Filter(filter: LearningFilter): LearningFilter {
    if (filter.grade && this.normalizeGrade(filter.grade) !== "grade 8") {
      throw new HttpError(403, "GRADE_ACCESS_DENIED", "Learning records are limited to Grade 8.");
    }
    return { ...filter, grade: "Grade 8" };
  }

  private assignedGrade(student: UserProfile): string {
    const match = student.grade_section?.match(/\b(grade|year)\s*([1-9]\d*)\b/i);
    if (!match) {
      throw new HttpError(
        403,
        "STUDENT_GRADE_UNVERIFIED",
        "A System Admin must assign an official grade before learning content is available.",
      );
    }
    return `${match[1].toLowerCase()} ${Number(match[2])}`;
  }

  private normalizeGrade(grade: string): string {
    const match = grade.trim().match(/\b(grade|year)\s*([1-9]\d*)\b/i);
    return match
      ? `${match[1].toLowerCase()} ${Number(match[2])}`
      : grade.trim().toLowerCase();
  }

  private validateGrade8Subject(subject: string, grade: string) {
    if (this.normalizeGrade(grade) !== "grade 8") {
      throw new HttpError(400, "INVALID_GRADE", "Learning content is limited to Grade 8.");
    }
    if (!GRADE_8_SUBJECTS.some((course) => course === subject.trim())) {
      throw new HttpError(
        400,
        "INVALID_GRADE_8_SUBJECT",
        "Choose one of the six SAAMEP Grade 8 courses.",
      );
    }
  }

  private requireOwnership(actor: UserProfile, ownerId: string | undefined, notFoundCode: string) {
    if (!ownerId) throw new HttpError(404, notFoundCode, "The requested learning record was not found.");
    if (actor.role !== "Admin" && actor.id !== ownerId) {
      throw new HttpError(403, "CONTENT_NOT_OWNED", "You can only manage learning content you created.");
    }
  }
}

function supportedGradeSection(value: string | null | undefined): 8 | null {
  if (!value) return null;
  const gradeMatch = value.match(/\b(?:grade|year)\s*(8)\b/i);
  const compactMatch = value.match(/^\s*(8)(?:\s*[-/]\s*[a-z])?\s*$/i);
  const grade = Number(gradeMatch?.[1] ?? compactMatch?.[1]);
  return grade === 8 ? grade : null;
}
