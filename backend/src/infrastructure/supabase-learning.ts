import { SupabaseClient } from "@supabase/supabase-js";
import { randomUUID } from "node:crypto";
import { createReadStream } from "node:fs";
import { copyFile, mkdir, unlink } from "node:fs/promises";
import { constants } from "node:fs";
import path from "node:path";
import { LearningRepository } from "../application/ports";
import { HttpError } from "../domain/errors";
import { Language } from "../domain/language";
import { scoreLearningQuiz } from "../domain/quiz-scoring";
import { youtubeThumbnailUrl } from "../domain/youtube";
import {
  LearningFilter,
  LearningVideo,
  LearningVideoFilter,
  LearningVideoInput,
  LearningQuiz,
  LearningQuizFilter,
  LearningQuizInput,
  LearningQuizResult,
  LearningMaterial,
  LearningMaterialInput,
  StudentMaterialProgress,
  StudentMaterialProgressInput,
  LearningQuestion,
  LearningQuestionInput,
  QuizAnswerKey,
  QuizQuestion,
  QuizQuestionInput,
  QuizResultAnswer,
  QuizResultReviewItem,
  ParentLearningDashboard,
  QuizAnswer,
  QuizAttempt,
  QuizAttemptInput,
  TeacherStudentChapterPerformance,
  QuizReviewItem,
  SignedUpload,
  StudyPlan,
  StudyPlanDay,
  StudyPlanInput,
  StudyPlanProgressInput,
  StoredMaterialFile,
  TeacherContributionSummary,
  RegionalAttemptRecord,
  OfficialRegionalResult,
  RegionalResultFilter,
  RegionalResultUploadInput,
} from "../domain/learning-models";

type Row = Record<string, unknown>;

export class SupabaseLearningRepository implements LearningRepository {
  constructor(
    private readonly db: SupabaseClient,
    private readonly materialStorage: "local" | "supabase" = "supabase",
  ) {}

  async getTeacherContributionSummary(
    teacherId: string,
  ): Promise<TeacherContributionSummary> {
    const [books, paperExams, quizzes, pastExams, videos, studyPlans] =
      await Promise.all([
        this.db.from("learning_materials").select("id", { count: "exact", head: true })
          .eq("teacher_id", teacherId)
          .in("type", ["Textbook", "Reference Book", "PDF Notes"]),
        this.db.from("learning_materials").select("id", { count: "exact", head: true })
          .eq("teacher_id", teacherId).in("type", ["Past Exam", "past_exam"]),
        this.db.from("quizzes").select("quiz_id", { count: "exact", head: true })
          .eq("teacher_id", teacherId).neq("exam_type", "PAST_EXAM"),
        this.db.from("quizzes").select("quiz_id", { count: "exact", head: true })
          .eq("teacher_id", teacherId).eq("exam_type", "PAST_EXAM"),
        this.db.from("videos").select("video_id", { count: "exact", head: true })
          .eq("teacher_id", teacherId),
        this.db.from("study_plans").select("plan_id", { count: "exact", head: true })
          .eq("teacher_id", teacherId),
      ]);
    const responses = [books, paperExams, quizzes, pastExams, videos, studyPlans];
    for (const [index, response] of responses.entries()) {
      if (response.error) {
        this.fail(response.error, `teacher-contribution-summary-${index}`);
      }
    }
    return {
      books: books.count ?? 0,
      quizzes: quizzes.count ?? 0,
      pastExams: (paperExams.count ?? 0) + (pastExams.count ?? 0),
      videos: videos.count ?? 0,
      studyPlans: studyPlans.count ?? 0,
    };
  }

  async listVideos(
    filter: LearningVideoFilter,
    teacherId?: string,
  ): Promise<LearningVideo[]> {
    let query = this.db.from("videos")
      .select("*, courses!inner(course_name)")
      .order("created_at", { ascending: false });
    if (filter.subject) query = query.eq("courses.course_name", filter.subject);
    if (filter.grade) query = query.eq("grade", filter.grade);
    if (teacherId) query = query.eq("teacher_id", teacherId);
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-videos");
    return ((data ?? []) as Row[]).map(mapLearningVideo);
  }

  async getVideo(id: string): Promise<LearningVideo | null> {
    const { data, error } = await this.db.from("videos")
      .select("*, courses!inner(course_name)")
      .eq("video_id", id)
      .maybeSingle();
    if (error) this.fail(error, "learning-get-video");
    return data ? mapLearningVideo(data as Row) : null;
  }

  async createVideo(
    authorId: string,
    input: LearningVideoInput,
  ): Promise<LearningVideo> {
    const courseId = await this.courseId(input.subject, input.grade);
    const { data, error } = await this.db.from("videos").insert({
      course_id: courseId,
      teacher_id: authorId,
      grade: input.grade,
      chapter: input.chapter.trim(),
      chapter_am: input.chapterAm?.trim() || null,
      title: input.title.trim(),
      title_am: input.titleAm?.trim() || null,
      description: input.description?.trim() || null,
      description_am: input.descriptionAm?.trim() || null,
      video_url: input.videoUrl.trim(),
      thumbnail_url: youtubeThumbnailUrl(input.videoUrl),
      duration_seconds: input.durationSeconds ?? null,
    }).select("*, courses!inner(course_name)").single();
    if (error) this.fail(error, "learning-create-video");
    return mapLearningVideo(data as Row);
  }

  async updateVideo(id: string, input: LearningVideoInput): Promise<LearningVideo> {
    const courseId = await this.courseId(input.subject, input.grade);
    const { data, error } = await this.db.from("videos").update({
      course_id: courseId,
      grade: input.grade,
      chapter: input.chapter.trim(),
      chapter_am: input.chapterAm?.trim() || null,
      title: input.title.trim(),
      title_am: input.titleAm?.trim() || null,
      description: input.description?.trim() || null,
      description_am: input.descriptionAm?.trim() || null,
      video_url: input.videoUrl.trim(),
      thumbnail_url: youtubeThumbnailUrl(input.videoUrl),
      duration_seconds: input.durationSeconds ?? null,
      updated_at: new Date().toISOString(),
    }).eq("video_id", id)
      .select("*, courses!inner(course_name)")
      .maybeSingle();
    if (error) this.fail(error, "learning-update-video");
    if (!data) throw new HttpError(404, "VIDEO_NOT_FOUND", "The requested video was not found.");
    return mapLearningVideo(data as Row);
  }

  async deleteVideo(id: string): Promise<void> {
    const { data, error } = await this.db.from("videos")
      .delete()
      .eq("video_id", id)
      .select("video_id")
      .maybeSingle();
    if (error) this.fail(error, "learning-delete-video");
    if (!data) throw new HttpError(404, "VIDEO_NOT_FOUND", "The requested video was not found.");
  }

  async listMaterials(filter: LearningFilter): Promise<LearningMaterial[]> {
    let query = this.db.from("learning_materials").select("*").order("updated_at", { ascending: false });
    if (filter.subject) query = query.eq("subject", filter.subject);
    if (filter.grade) query = query.eq("grade", filter.grade);
    if (filter.chapter) query = query.eq("chapter", filter.chapter);
    if (filter.type) {
      query = filter.type === "Past Exam"
        ? query.in("type", ["past_exam", "Past Exam"])
        : query.eq("type", filter.type);
    }
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-materials");
    return ((data ?? []) as Row[]).map(mapMaterial);
  }

  async getMaterial(id: string): Promise<LearningMaterial | null> {
    const { data: byId, error: idError } = await this.db
      .from("learning_materials").select("*").eq("id", id).maybeSingle();
    if (idError) this.fail(idError, "learning-get-material");
    if (byId) return mapMaterial(byId as Row);
    const { data, error } = await this.db
      .from("learning_materials").select("*")
      .eq("material_id", id).maybeSingle();
    if (error) this.fail(error, "learning-get-material");
    return data ? mapMaterial(data as Row) : null;
  }

  async listStudentMaterialProgress(
    studentId: string,
    materialIds: string[],
  ): Promise<StudentMaterialProgress[]> {
    if (materialIds.length === 0) return [];
    const { data, error } = await this.db
      .from("student_material_progress")
      .select("*")
      .eq("student_id", studentId)
      .in("material_id", materialIds);
    if (error) this.fail(error, "learning-list-student-material-progress");
    return ((data ?? []) as Row[]).map(mapStudentMaterialProgress);
  }

  async upsertStudentMaterialProgress(
    studentId: string,
    input: StudentMaterialProgressInput,
  ): Promise<StudentMaterialProgress> {
    const { data, error } = await this.db
      .from("student_material_progress")
      .upsert({
        student_id: studentId,
        material_id: input.materialId,
        last_chapter_index: input.lastChapterIndex,
        progress_percent: input.progressPercent,
        is_completed: input.progressPercent >= 100,
        last_read_at: new Date().toISOString(),
      }, { onConflict: "student_id,material_id" })
      .select("*")
      .single();
    if (error) this.fail(error, "learning-upsert-student-material-progress");
    return mapStudentMaterialProgress(data as Row);
  }

  async createMaterial(authorId: string, input: LearningMaterialInput): Promise<LearningMaterial> {
    const { data, error } = await this.db.from("learning_materials").insert({
      ...materialToRow(input),
      teacher_id: authorId,
      created_by: authorId,
    }).select("*").single();
    if (error) this.fail(error, "learning-create-material");
    return mapMaterial(data as Row);
  }

  async storeMaterialFile(
    authorId: string,
    originalName: string,
    mimeType: string,
    temporaryPath: string,
  ): Promise<StoredMaterialFile> {
    const safeName = originalName.replace(/[^a-zA-Z0-9._-]/g, "_").slice(-120);
    const objectName = `${authorId}/${randomUUID()}-${safeName}`;
    if (this.materialStorage === "local") {
      const directory = path.resolve(process.cwd(), "uploads", "materials");
      await mkdir(directory, { recursive: true });
      await copyFile(
        temporaryPath,
        path.join(directory, path.basename(objectName)),
        constants.COPYFILE_EXCL,
      );
      return {
        filePath: `local/${objectName}`,
        fileUrl: `/uploads/materials/${encodeURIComponent(path.basename(objectName))}`,
      };
    }

    const { error } = await this.db.storage.from("materials").upload(
      objectName,
      createReadStream(temporaryPath),
      {
        contentType: mimeType,
        upsert: false,
      },
    );
    if (error) this.fail(error, "learning-upload-material");
    return {
      filePath: `materials/${objectName}`,
      fileUrl: this.db.storage.from("materials").getPublicUrl(objectName).data.publicUrl,
    };
  }

  async deleteMaterialFile(filePath: string): Promise<void> {
    if (filePath.startsWith("local/")) {
      const name = path.basename(filePath.slice("local/".length));
      try {
        await unlink(path.resolve(process.cwd(), "uploads", "materials", name));
      } catch (error) {
        if (!isMissingFile(error)) throw error;
      }
      return;
    }
    if (filePath.startsWith("materials/")) {
      const { error } = await this.db.storage
        .from("materials")
        .remove([filePath.slice("materials/".length)]);
      if (error) this.fail(error, "learning-delete-material-file");
    }
  }

  async updateMaterial(
    id: string,
    input: LearningMaterialInput,
  ): Promise<LearningMaterial> {
    const { data, error } = await this.db
      .from("learning_materials")
      .update({ ...materialToRow(input), updated_at: new Date().toISOString() })
      .eq("id", id)
      .select("*")
      .maybeSingle();
    if (error) this.fail(error, "learning-update-material");
    if (!data) throw new HttpError(404, "MATERIAL_NOT_FOUND", "The requested learning record was not found.");
    return mapMaterial(data as Row);
  }

  async deleteMaterial(id: string): Promise<void> {
    const existing = await this.getMaterial(id);
    if (!existing) throw new HttpError(404, "MATERIAL_NOT_FOUND", "The requested learning record was not found.");
    if (existing.filePath &&
        !/^https?:\/\//i.test(existing.filePath) &&
        !existing.filePath.startsWith(`${existing.createdBy}/`)) {
      await this.deleteMaterialFile(existing.filePath);
    } else if (existing.filePath?.startsWith(`${existing.createdBy}/`)) {
      const { error: storageError } = await this.db.storage
        .from("learning-materials")
        .remove([existing.filePath]);
      if (storageError) this.fail(storageError, "learning-delete-material-file");
    }
    const { data, error } = await this.db
      .from("learning_materials").delete().eq("id", id).select("id").maybeSingle();
    if (error) this.fail(error, "learning-delete-material");
    if (!data) throw new HttpError(404, "MATERIAL_NOT_FOUND", "The requested learning record was not found.");
  }

  async createMaterialUpload(authorId: string, fileName: string, _contentType: string): Promise<SignedUpload> {
    const safeName = fileName.replace(/[^a-zA-Z0-9._-]/g, "_").slice(-120);
    const path = `${authorId}/${randomUUID()}-${safeName}`;
    const { data, error } = await this.db.storage
      .from("learning-materials")
      .createSignedUploadUrl(path, { upsert: false });
    if (error) this.fail(error, "learning-sign-material-upload");
    return { path: data.path, signedUrl: data.signedUrl, token: data.token };
  }

  async createMaterialDownload(
    filePath: string,
    fileName?: string,
  ): Promise<string> {
    if (/^https?:\/\//i.test(filePath)) return filePath;
    const downloadName = fileName ?? path.basename(filePath);
    const isWordDocument = /\.(?:doc|docx)$/i.test(downloadName);
    if (filePath.startsWith("local/")) {
      const storedName = encodeURIComponent(path.basename(filePath));
      if (!isWordDocument) return `/uploads/materials/${storedName}`;
      return `/learning/materials/local-files/${storedName}` +
        `?downloadName=${encodeURIComponent(downloadName)}`;
    }
    if (filePath.startsWith("materials/")) {
      const { data, error } = await this.db.storage
        .from("materials")
        .createSignedUrl(
          filePath.slice("materials/".length),
          60 * 60,
          isWordDocument ? { download: downloadName } : undefined,
        );
      if (error) this.fail(error, "learning-sign-material-download");
      return data.signedUrl;
    }
    const { data, error } = await this.db.storage
      .from("learning-materials")
      .createSignedUrl(
        filePath,
        60 * 60,
        isWordDocument ? { download: downloadName } : undefined,
      );
    if (error) this.fail(error, "learning-sign-material-download");
    return data.signedUrl;
  }

  async listQuestions(filter: LearningFilter): Promise<LearningQuestion[]> {
    let query = this.db.from("learning_questions").select("*").order("created_at", { ascending: false });
    if (filter.subject) query = query.eq("subject", filter.subject);
    if (filter.grade) query = query.eq("grade", filter.grade);
    if (filter.chapter) query = query.eq("chapter", filter.chapter);
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-questions");
    return ((data ?? []) as Row[]).map(mapQuestion);
  }

  async getQuestions(ids: string[]): Promise<LearningQuestion[]> {
    if (ids.length === 0) return [];
    const { data, error } = await this.db
      .from("learning_questions").select("*").in("id", ids);
    if (error) this.fail(error, "learning-get-questions");
    return ((data ?? []) as Row[]).map(mapQuestion);
  }

  async createQuestion(authorId: string, input: LearningQuestionInput): Promise<LearningQuestion> {
    const { data, error } = await this.db.from("learning_questions").insert({
      ...questionToRow(input),
      created_by: authorId,
    }).select("*").single();
    if (error) this.fail(error, "learning-create-question");
    return mapQuestion(data as Row);
  }

  async updateQuestion(
    id: string,
    input: LearningQuestionInput,
  ): Promise<LearningQuestion> {
    const { data, error } = await this.db
      .from("learning_questions")
      .update({ ...questionToRow(input), updated_at: new Date().toISOString() })
      .eq("id", id)
      .select("*")
      .maybeSingle();
    if (error) this.fail(error, "learning-update-question");
    if (!data) throw new HttpError(404, "QUESTION_NOT_FOUND", "The requested question was not found.");
    return mapQuestion(data as Row);
  }

  async deleteQuestion(id: string): Promise<void> {
    const { data, error } = await this.db
      .from("learning_questions").delete().eq("id", id).select("id").maybeSingle();
    if (error) this.fail(error, "learning-delete-question");
    if (!data) throw new HttpError(404, "QUESTION_NOT_FOUND", "The requested question was not found.");
  }

  async listQuizzes(
    filter: LearningQuizFilter,
    teacherId?: string,
    publishedOnly = false,
  ): Promise<LearningQuiz[]> {
    let coursesQuery = this.db.from("courses").select("course_id,course_name,grade");
    if (filter.subject) coursesQuery = coursesQuery.eq("course_name", filter.subject);
    if (filter.grade) coursesQuery = coursesQuery.eq("grade", `Grade ${filter.grade}`);
    const { data: courses, error: coursesError } = await coursesQuery;
    if (coursesError) this.fail(coursesError, "learning-list-quiz-courses");
    const rows = (courses ?? []) as Row[];
    if (rows.length === 0) return [];
    const courseIds = rows.map((row) => stringValue(row.course_id));
    const courseById = new Map(
      rows.map((row) => [
        stringValue(row.course_id),
        { subject: stringValue(row.course_name), grade: stringValue(row.grade) },
      ]),
    );
    let query = this.db.from("quizzes").select("*,questions(count)")
      .in("course_id", courseIds)
      .order("created_at", { ascending: false });
    if (teacherId) query = query.eq("teacher_id", teacherId);
    if (publishedOnly) query = query.eq("is_published", true);
    if (filter.chapter) query = query.eq("chapter", filter.chapter);
    if (filter.examType) query = query.eq("exam_type", filter.examType);
    if (filter.examMode) query = query.eq("exam_mode", filter.examMode);
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-quizzes");
    return ((data ?? []) as Row[]).map((row) => {
      const quiz = mapLearningQuiz(
        row,
        courseById.get(stringValue(row.course_id)),
      );
      const questionCounts = Array.isArray(row.questions)
        ? row.questions as Row[]
        : [];
      return {
        ...quiz,
        questionCount: questionCounts.length === 0
          ? 0
          : numberValue(questionCounts[0].count),
      };
    });
  }

  async getQuiz(id: string): Promise<LearningQuiz | null> {
    const { data, error } = await this.db.from("quizzes").select("*")
      .eq("quiz_id", id).maybeSingle();
    if (error) this.fail(error, "learning-get-quiz");
    if (!data) return null;
    const row = data as Row;
    const { data: course, error: courseError } = await this.db.from("courses")
      .select("course_name,grade").eq("course_id", stringValue(row.course_id))
      .maybeSingle();
    if (courseError) this.fail(courseError, "learning-get-quiz-course");
    return mapLearningQuiz(row, course ? {
      subject: stringValue((course as Row).course_name),
      grade: stringValue((course as Row).grade),
    } : undefined);
  }

  async createQuiz(authorId: string, input: LearningQuizInput): Promise<LearningQuiz> {
    const courseId = await this.courseId(input.subject, input.grade);
    const { data, error } = await this.db.from("quizzes").insert({
      course_id: courseId,
      teacher_id: authorId,
      grade: input.grade,
      exam_type: input.examType ?? "CHAPTER_QUIZ",
      exam_year: input.examYear?.trim() || null,
      title: input.title.trim(),
      title_am: input.titleAm?.trim() || null,
      chapter: input.chapter.trim(),
      chapter_am: input.chapterAm?.trim() || null,
      duration_minutes: input.durationMinutes,
      difficulty: input.difficulty ?? "Standard",
      is_published: input.isPublished,
    }).select("*").single();
    if (error) this.fail(error, "learning-create-quiz");
    const quiz = mapLearningQuiz(data as Row, { subject: input.subject, grade: `Grade ${input.grade}` });
    for (const question of input.questions ?? []) {
      await this.createQuizQuestion(quiz.id, question);
    }
    return quiz;
  }

  async updateQuiz(id: string, input: Partial<LearningQuizInput>): Promise<LearningQuiz> {
    const changes: Row = { updated_at: new Date().toISOString() };
    if (input.subject !== undefined || input.grade !== undefined) {
      const current = await this.getQuiz(id);
      if (!current) throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
      const subject = input.subject ?? current.subject;
      const grade = input.grade ?? current.grade;
      changes.course_id = await this.courseId(subject, grade);
      changes.grade = grade;
    }
    if (input.title !== undefined) changes.title = input.title.trim();
    if (input.titleAm !== undefined) changes.title_am = input.titleAm.trim();
    if (input.chapter !== undefined) changes.chapter = input.chapter.trim();
    if (input.chapterAm !== undefined) changes.chapter_am = input.chapterAm.trim();
    if (input.durationMinutes !== undefined) changes.duration_minutes = input.durationMinutes;
    if (input.difficulty !== undefined) changes.difficulty = input.difficulty;
    if (input.isPublished !== undefined) changes.is_published = input.isPublished;
    if (input.examType !== undefined) changes.exam_type = input.examType;
    if (input.examYear !== undefined) changes.exam_year = input.examYear.trim();
    const { data, error } = await this.db.from("quizzes").update(changes)
      .eq("quiz_id", id).select("*").maybeSingle();
    if (error) this.fail(error, "learning-update-quiz");
    if (!data) throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
    return (await this.getQuiz(id)) ?? mapLearningQuiz(data as Row);
  }

  async deleteQuiz(id: string): Promise<void> {
    const { data, error } = await this.db.from("quizzes").delete()
      .eq("quiz_id", id).select("quiz_id").maybeSingle();
    if (error) this.fail(error, "learning-delete-quiz");
    if (!data) throw new HttpError(404, "QUIZ_NOT_FOUND", "The requested quiz was not found.");
  }

  async listQuizQuestions(quizId: string, includeAnswerKey: boolean): Promise<QuizQuestion[]> {
    const { data, error } = await this.db.from("questions").select("*")
      .eq("quiz_id", quizId).order("created_at", { ascending: true });
    if (error) this.fail(error, "learning-list-quiz-questions");
    return ((data ?? []) as Row[]).map((row) => mapQuizQuestion(row, includeAnswerKey));
  }

  async getQuizQuestion(id: string): Promise<QuizQuestion | null> {
    const { data, error } = await this.db.from("questions").select("*")
      .eq("question_id", id).maybeSingle();
    if (error) this.fail(error, "learning-get-quiz-question");
    return data ? mapQuizQuestion(data as Row, true) : null;
  }

  async createQuizQuestion(quizId: string, input: QuizQuestionInput): Promise<QuizQuestion> {
    const { data, error } = await this.db.from("questions").insert({
      quiz_id: quizId,
      ...quizQuestionToRow(input),
    }).select("*").single();
    if (error) this.fail(error, "learning-create-quiz-question");
    return mapQuizQuestion(data as Row, true);
  }

  async updateQuizQuestion(id: string, input: QuizQuestionInput): Promise<QuizQuestion> {
    const { data, error } = await this.db.from("questions")
      .update({ ...quizQuestionToRow(input), updated_at: new Date().toISOString() })
      .eq("question_id", id).select("*").maybeSingle();
    if (error) this.fail(error, "learning-update-quiz-question");
    if (!data) throw new HttpError(404, "QUIZ_QUESTION_NOT_FOUND", "The requested quiz question was not found.");
    return mapQuizQuestion(data as Row, true);
  }

  async deleteQuizQuestion(id: string): Promise<void> {
    const { data, error } = await this.db.from("questions").delete()
      .eq("question_id", id).select("question_id").maybeSingle();
    if (error) this.fail(error, "learning-delete-quiz-question");
    if (!data) throw new HttpError(404, "QUIZ_QUESTION_NOT_FOUND", "The requested quiz question was not found.");
  }

  async createLearningQuizResult(
    studentId: string,
    quiz: LearningQuiz,
    answers: QuizResultAnswer[],
    questions: QuizQuestion[],
  ): Promise<LearningQuizResult> {
    const answerById = new Map(answers.map((answer) => [answer.questionId, answer.answer]));
    const review: QuizResultReviewItem[] = questions.map((question) => ({
      questionId: question.id,
      questionText: question.questionText,
      questionTextAm: question.questionTextAm,
      options: question.options,
      optionsAm: question.optionsAm,
      correctAnswer: question.correctAnswer!,
      answer: answerById.get(question.id) ?? null,
      explanation: question.explanation,
    }));
    const score = scoreLearningQuiz(questions, answers).score;
    const { data, error } = await this.db.rpc("learning_record_quiz_result", {
      p_student_id: studentId,
      p_quiz_id: quiz.id,
      p_course_id: quiz.courseId,
      p_chapter: quiz.chapter,
      p_score: score,
      p_total_questions: review.length,
      p_answers: answers,
      p_review: review,
    });
    if (error) this.fail(error, "learning-record-quiz-result");
    const row = Array.isArray(data) ? data[0] : data;
    if (!row || typeof row !== "object") {
      throw new HttpError(503, "QUIZ_RESULT_UNCONFIRMED", "The quiz result could not be confirmed.");
    }
    return mapLearningQuizResult(row as Row);
  }

  async getLearningQuizResult(studentId: string, resultId: string): Promise<LearningQuizResult | null> {
    const { data, error } = await this.db.from("results").select("*")
      .eq("result_id", resultId).eq("student_id", studentId).maybeSingle();
    if (error) this.fail(error, "learning-get-quiz-result");
    if (!data) return null;
    const result = data as Row;
    const { data: quiz, error: quizError } = await this.db.from("quizzes")
      .select("exam_mode")
      .eq("quiz_id", stringValue(result.quiz_id))
      .maybeSingle();
    if (quizError) this.fail(quizError, "learning-get-quiz-result-quiz");
    if ((quiz as Row | null)?.exam_mode === "regional_exam") return null;
    return mapLearningQuizResult(result);
  }

  async getCachedQuizExplanation(
    questionId: string,
    studentChoice: string,
    language: Language,
  ): Promise<{ explanation: string; modelUsed: string } | null> {
    const { data, error } = await this.db.from("ai_explanations")
      .select("explanation_text,model_used")
      .eq("question_id", questionId)
      .eq("student_choice", studentChoice)
      .eq("language", language)
      .maybeSingle();
    if (error) this.fail(error, "learning-get-ai-explanation");
    return data
      ? {
          explanation: stringValue((data as Row).explanation_text),
          modelUsed: stringValue((data as Row).model_used),
        }
      : null;
  }

  async cacheQuizExplanation(
    questionId: string,
    studentChoice: string,
    explanation: string,
    modelUsed: string,
    language: Language,
  ): Promise<void> {
    const { error } = await this.db.from("ai_explanations").upsert({
      question_id: questionId,
      student_choice: studentChoice,
      language,
      explanation_text: explanation,
      model_used: modelUsed,
      created_at: new Date().toISOString(),
    }, { onConflict: "question_id,student_choice,language" });
    if (error) this.fail(error, "learning-cache-ai-explanation");
  }

  private async courseId(subject: string, grade: 8): Promise<string> {
    const { data, error } = await this.db.from("courses").select("course_id")
      .eq("course_name", subject).eq("grade", `Grade ${grade}`).maybeSingle();
    if (error) this.fail(error, "learning-find-course");
    if (!data) throw new HttpError(400, "COURSE_NOT_FOUND", "Select one of the six supported Grade 8 subjects.");
    return stringValue((data as Row).course_id);
  }

  async createRegionalExamAttempt(
    studentUserId: string,
    input: {
      quizId: string;
      subject: string;
      assessment: string;
      examYear: string;
      score: number;
      total: number;
      answers: QuizAttempt["answers"];
      review: QuizAttempt["review"];
    },
  ): Promise<QuizAttempt> {
    const { data, error } = await this.db.from("quiz_attempts").insert({
      student_user_id: studentUserId,
      quiz_id: input.quizId,
      subject: input.subject,
      assessment: input.assessment,
      score: input.score,
      total: input.total,
      percentage: input.total === 0 ? 0 : Math.round(input.score * 10000 / input.total) / 100,
      answers: input.answers,
      review: input.review,
      exam_mode: "regional_exam",
      exam_year: input.examYear,
      release_status: "pending_release",
      published_by_admin_id: null,
      published_at: null,
      released_by: null,
      released_at: null,
    }).select("*").single();
    if (error) this.fail(error, "learning-record-regional-attempt");
    if (!data) {
      throw new HttpError(503, "QUIZ_ATTEMPT_UNCONFIRMED", "The sealed quiz result could not be confirmed.");
    }
    return mapAttempt(data as Row);
  }

  async listPendingRegionalAttempts(studentUserId: string) {
    const { data, error } = await this.db.from("quiz_attempts")
      .select("id,subject,assessment,exam_year,completed_at")
      .eq("student_user_id", studentUserId)
      .eq("exam_mode", "regional_exam")
      .eq("release_status", "pending_release")
      .order("completed_at", { ascending: false });
    if (error) this.fail(error, "learning-list-pending-regional-attempts");
    return ((data ?? []) as Row[]).map((row) => ({
      id: stringValue(row.id),
      subject: stringValue(row.subject),
      assessment: stringValue(row.assessment),
      examYear: nullableString(row.exam_year),
      completedAt: stringValue(row.completed_at),
    }));
  }

  async listRegionalAttemptRecords(
    filter: RegionalResultFilter,
  ): Promise<RegionalAttemptRecord[]> {
    let query = this.db.from("quiz_attempts").select("*")
      .eq("exam_mode", "regional_exam")
      .order("completed_at", { ascending: false });
    if (filter.year) query = query.eq("exam_year", filter.year);
    if (filter.subject) query = query.eq("subject", filter.subject);
    if (filter.releaseStatus) query = query.eq("release_status", filter.releaseStatus);
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-regional-attempts");
    const rows = (data ?? []) as Row[];
    const students = await this.getRegionalStudents(
      [...new Set(rows.map((row) => stringValue(row.student_user_id)))],
    );
    return rows.flatMap((row) => {
      const studentId = stringValue(row.student_user_id);
      const student = students.get(studentId);
      if (!student ||
          student.school !== "MAU Community School" ||
          !isGrade8Section(student.gradeSection) ||
          (filter.section &&
           student.gradeSection?.toLowerCase() !== filter.section.toLowerCase())) {
        return [];
      }
      return [{
        id: stringValue(row.id),
        student_id: studentId,
        student_username: student.username,
        roll_no: student.rollNo,
        status: resultStatus(numberValue(row.score), numberValue(row.total)),
        section: student.gradeSection ?? "",
        exam_year: stringValue(row.exam_year),
        subject: stringValue(row.subject),
        score: numberValue(row.score),
        total_questions: numberValue(row.total),
        percentage: numberValue(row.percentage),
        release_status: row.release_status === "pending_release"
          ? "pending_release" as const
          : "published" as const,
        completed_at: stringValue(row.completed_at),
        published_at: nullableString(row.published_at) ?? nullableString(row.released_at),
        published_by_admin_id: nullableString(row.published_by_admin_id) ??
          nullableString(row.released_by),
        source: "submitted_exam" as const,
      }];
    });
  }

  async publishRegionalAttemptIds(attemptIds: string[], adminUserId: string): Promise<string[]> {
    if (attemptIds.length === 0) return [];
    const { data, error } = await this.db.rpc("publish_regional_attempts", {
      p_attempt_ids: attemptIds,
      p_admin_user_id: adminUserId,
    });
    if (error) this.fail(error, "learning-publish-regional-attempts");
    const rows = Array.isArray(data) ? data as Row[] : data ? [data as Row] : [];
    return rows.map((row) => stringValue(row.id)).filter(Boolean);
  }

  async upsertOfficialRegionalResults(
    records: Array<RegionalResultUploadInput & {
      studentId: string;
      studentUsername: string;
      rollNo: string | null;
      publishedByAdminId: string;
    }>,
  ): Promise<Array<{ studentId: string; examYear: string; subject: string }>> {
    if (records.length === 0) return [];
    const rows = records.map((record) => ({
      student_id: record.studentId,
      student_username: record.studentUsername,
      roll_no: record.rollNo,
      student_user_id: record.studentId,
      exam_year: record.exam_year,
      subject: record.subject,
      score: record.score,
      total_questions: record.total_questions,
      percentage: Math.round(record.score * 10000 / record.total_questions) / 100,
      status: resultStatus(record.score, record.total_questions),
      release_status: "published",
      published_by_admin_id: record.publishedByAdminId,
      published_at: new Date().toISOString(),
      released_by: record.publishedByAdminId,
      released_at: new Date().toISOString(),
      source: "admin_upload",
      source_attempt_id: null,
    }));
    const { data, error } = await this.db.from("official_regional_results")
      .upsert(rows, { onConflict: "student_id,exam_year,subject" })
      .select("student_id,exam_year,subject");
    if (error) this.fail(error, "learning-upload-regional-results");
    return ((data ?? []) as Row[]).map((row) => ({
      studentId: stringValue(row.student_id),
      examYear: stringValue(row.exam_year),
      subject: stringValue(row.subject),
    }));
  }

  async listOfficialRegionalResults(
    studentUserId?: string,
  ): Promise<OfficialRegionalResult[]> {
    let query = this.db.from("official_regional_results").select("*")
      .order("published_at", { ascending: false });
    if (studentUserId) query = query.eq("student_id", studentUserId);
    const { data, error } = await query;
    if (error) this.fail(error, "learning-list-official-regional-results");
    const rows = (data ?? []) as Row[];
    const students = await this.getRegionalStudents(
      [...new Set(rows.map((row) =>
        stringValue(row.student_id) || stringValue(row.student_user_id),
      ))],
    );
    return rows.flatMap((row) => {
      const studentId = stringValue(row.student_id) || stringValue(row.student_user_id);
      const student = students.get(studentId);
      if (!student ||
          student.school !== "MAU Community School" ||
          !isGrade8Section(student.gradeSection)) return [];
      return [{
        id: stringValue(row.id),
        student_id: studentId,
        student_username: stringValue(row.student_username) || student.username,
        roll_no: nullableString(row.roll_no) ?? student.rollNo,
        status: row.status === "Promoted" || row.status === "Needs Support"
          ? row.status
          : resultStatus(numberValue(row.score), numberValue(row.total_questions)),
        section: student.gradeSection ?? "",
        exam_year: stringValue(row.exam_year),
        subject: stringValue(row.subject),
        score: numberValue(row.score),
        total_questions: numberValue(row.total_questions),
        percentage: numberValue(row.percentage),
        release_status: "published" as const,
        published_at: stringValue(row.published_at) || stringValue(row.released_at),
        published_by_admin_id: stringValue(row.published_by_admin_id) ||
          stringValue(row.released_by),
        source: row.source === "submitted_exam" || row.source === "attempt"
          ? "submitted_exam" as const
          : "admin_upload" as const,
      }];
    });
  }

  async resolveRegionalStudent(identifier: string) {
    const normalized = identifier.trim();
    const { data: userRows, error: userError } = await this.db.from("users")
      .select("id,username,full_name,school")
      .eq("role", "Student")
      .eq("school", "MAU Community School")
      .eq("username", normalized.toLowerCase())
      .limit(1);
    if (userError) this.fail(userError, "learning-resolve-regional-student");
    let user: Row | undefined = ((userRows ?? []) as Row[])[0];
    if (!user) {
      const { data: profileRows, error: profileError } = await this.db.from("student_profiles")
        .select("user_id")
        .eq("roll_no", normalized)
        .limit(1);
      if (profileError) this.fail(profileError, "learning-resolve-regional-roll-number");
      const userId = stringValue(((profileRows ?? []) as Row[])[0]?.user_id);
      if (!userId) return null;
      const { data: resolved, error: resolvedError } = await this.db.from("users")
        .select("id,username,full_name,school")
        .eq("id", userId)
        .eq("role", "Student")
        .eq("school", "MAU Community School")
        .maybeSingle();
      if (resolvedError) this.fail(resolvedError, "learning-resolve-regional-roll-user");
      if (resolved) user = resolved as Row;
    }
    if (!user) return null;
    const students = await this.getRegionalStudents([stringValue(user.id)]);
    const student = students.get(stringValue(user.id));
    if (!student) return null;
    return {
      id: student.id,
      username: student.username,
      fullName: student.fullName,
      school: student.school,
      gradeSection: student.gradeSection,
      rollNo: student.rollNo,
    };
  }

  private async getRegionalStudents(userIds: string[]) {
    if (userIds.length === 0) return new Map<string, {
      id: string;
      username: string;
      fullName: string;
      school: string;
      gradeSection: string | null;
      rollNo: string | null;
    }>();
    const [usersResult, profilesResult] = await Promise.all([
      this.db.from("users").select("id,username,full_name,school,role").in("id", userIds),
      this.db.from("student_profiles").select("user_id,grade_section,roll_no").in("user_id", userIds),
    ]);
    if (usersResult.error) this.fail(usersResult.error, "learning-regional-students");
    if (profilesResult.error) this.fail(profilesResult.error, "learning-regional-student-profiles");
    const profiles = new Map(
      ((profilesResult.data ?? []) as Row[]).map((row) => [
        stringValue(row.user_id),
        {
          gradeSection: stringValue(row.grade_section) || null,
          rollNo: nullableString(row.roll_no),
        },
      ]),
    );
    return new Map(((usersResult.data ?? []) as Row[])
      .filter((row) => row.role === "Student")
      .map((row) => {
        const id = stringValue(row.id);
        return [id, {
          id,
          username: stringValue(row.username),
          fullName: stringValue(row.full_name),
          school: stringValue(row.school),
          gradeSection: profiles.get(id)?.gradeSection ?? null,
          rollNo: profiles.get(id)?.rollNo ?? null,
        }];
      }));
  }

  private async listManagedQuizAttempts(studentId: string): Promise<QuizAttempt[]> {
    const { data: resultRows, error: resultError } = await this.db.from("results")
      .select("*").eq("student_id", studentId).order("submitted_at", { ascending: false });
    if (resultError) this.fail(resultError, "learning-list-quiz-results");
    const results = (resultRows ?? []) as Row[];
    if (results.length === 0) return [];
    const quizIds = [...new Set(results.map((row) => stringValue(row.quiz_id)))];
    const { data: quizRows, error: quizError } = await this.db.from("quizzes")
      .select("*").in("quiz_id", quizIds);
    if (quizError) this.fail(quizError, "learning-list-result-quizzes");
    const quizzes = (quizRows ?? []) as Row[];
    const courseIds = [...new Set(quizzes.map((row) => stringValue(row.course_id)))];
    const { data: courseRows, error: courseError } = await this.db.from("courses")
      .select("course_id,course_name").in("course_id", courseIds);
    if (courseError) this.fail(courseError, "learning-list-result-courses");
    const quizById = new Map(quizzes.map((row) => [stringValue(row.quiz_id), row]));
    const subjectByCourse = new Map(
      ((courseRows ?? []) as Row[]).map((row) => [
        stringValue(row.course_id),
        stringValue(row.course_name),
      ]),
    );
    return results.flatMap((row) => {
      const quiz = quizById.get(stringValue(row.quiz_id));
      if (!quiz || quiz.exam_mode === "regional_exam") return [];
      const subject = subjectByCourse.get(stringValue(quiz.course_id)) ?? "";
      const review = objectArray(row.review).map((item) => ({
        questionId: stringValue(item.questionId),
        subject,
        chapter: stringValue(quiz.chapter),
        prompt: stringValue(item.questionText),
        options: stringArray(item.options),
        correctIndex: "ABCD".indexOf(stringValue(item.correctAnswer)),
        answerIndex: item.answer == null
          ? -1
          : "ABCD".indexOf(stringValue(item.answer)),
        explanation: nullableString(item.explanation),
      }));
      return [{
        id: stringValue(row.result_id),
        studentUserId: stringValue(row.student_id),
        subject,
        assessment: stringValue(quiz.title),
        assessmentAm: nullableString(quiz.title_am),
        score: numberValue(row.score),
        total: numberValue(row.total_questions),
        percentage: numberValue(row.percentage),
        answers: objectArray(row.answers).map((answer) => ({
          questionId: stringValue(answer.questionId),
          answerIndex: answer.answer == null
            ? -1
            : "ABCD".indexOf(stringValue(answer.answer)),
        })),
        review,
        completedAt: stringValue(row.submitted_at),
        quizId: stringValue(quiz.quiz_id),
        chapter: stringValue(quiz.chapter),
        chapterAm: nullableString(quiz.chapter_am),
        examType: stringValue(quiz.exam_type) === "PAST_EXAM"
          ? "PAST_EXAM" as const
          : "CHAPTER_QUIZ" as const,
        examYear: nullableString(quiz.exam_year),
        grade: 8,
      }];
    });
  }

  async createQuizAttempt(
    studentUserId: string,
    input: QuizAttemptInput,
    questions: LearningQuestion[],
  ): Promise<QuizAttempt> {
    const answerById = new Map(input.answers.map((answer) => [answer.questionId, answer.answerIndex]));
    const review: QuizReviewItem[] = questions.map((question) => ({
      questionId: question.id,
      subject: question.subject,
      chapter: question.chapter,
      prompt: question.prompt,
      options: question.options,
      correctIndex: question.correctIndex,
      answerIndex: answerById.get(question.id) ?? -1,
      explanation: question.explanation,
    }));
    const score = review.filter((item) => item.answerIndex === item.correctIndex).length;
    const { data, error } = await this.db.rpc("learning_record_attempt", {
      p_student_user_id: studentUserId,
      p_subject: input.subject,
      p_assessment: input.assessment,
      p_score: score,
      p_total: review.length,
      p_answers: input.answers,
      p_review: review,
    });
    if (error) this.fail(error, "learning-record-quiz-attempt");
    const row = Array.isArray(data) ? data[0] : data;
    if (!row || typeof row !== "object") {
      throw new HttpError(503, "QUIZ_ATTEMPT_UNCONFIRMED", "The quiz result could not be confirmed.");
    }
    return mapAttempt(row as Row);
  }

  async getQuizAttempt(studentUserId: string, attemptId: string): Promise<QuizAttempt | null> {
    const { data, error } = await this.db.from("quiz_attempts").select("*")
      .eq("id", attemptId).eq("student_user_id", studentUserId)
      .neq("exam_mode", "regional_exam")
      .neq("release_status", "pending_release")
      .maybeSingle();
    if (error) this.fail(error, "learning-get-quiz-attempt");
    return data ? mapAttempt(data as Row) : null;
  }

  async listQuizAttempts(studentUserId: string): Promise<QuizAttempt[]> {
    const { data, error } = await this.db.from("quiz_attempts").select("*")
      .eq("student_user_id", studentUserId)
      .neq("exam_mode", "regional_exam")
      .neq("release_status", "pending_release")
      .order("completed_at", { ascending: false });
    if (error) this.fail(error, "learning-list-quiz-attempts");
    const legacy = ((data ?? []) as Row[]).map(mapAttempt);
    const managed = await this.listManagedQuizAttempts(studentUserId);
    return [...legacy, ...managed].sort(
      (left, right) => right.completedAt.localeCompare(left.completedAt),
    );
  }

  async listStudentChapterPerformance(
    studentUserId: string,
  ): Promise<TeacherStudentChapterPerformance[]> {
    const { data, error } = await this.db.from("performance").select("*")
      .eq("student_id", studentUserId)
      .order("last_attempt_at", { ascending: false });
    if (error) this.fail(error, "learning-list-student-performance");
    const rows = (data ?? []) as Row[];
    if (rows.length === 0) return [];

    const courseIds = [...new Set(rows.map((row) => stringValue(row.course_id)))];
    const { data: courseRows, error: courseError } = await this.db.from("courses")
      .select("course_id,course_name").in("course_id", courseIds);
    if (courseError) this.fail(courseError, "learning-list-performance-courses");
    const quizIds = [...new Set(rows.map((row) => stringValue(row.quiz_id)))];
    const { data: quizRows, error: quizError } = await this.db.from("quizzes")
      .select("quiz_id,exam_type,exam_mode").in("quiz_id", quizIds);
    if (quizError) this.fail(quizError, "learning-list-performance-quizzes");
    const subjectByCourse = new Map(
      ((courseRows ?? []) as Row[]).map((row) => [
        stringValue(row.course_id),
        stringValue(row.course_name),
      ]),
    );
    const examTypeByQuiz = new Map<string, "PAST_EXAM" | "CHAPTER_QUIZ">();
    const regionalQuizIds = new Set<string>();
    for (const quiz of (quizRows ?? []) as Row[]) {
      const quizId = stringValue(quiz.quiz_id);
      if (quiz.exam_mode === "regional_exam") regionalQuizIds.add(quizId);
      examTypeByQuiz.set(
        quizId,
        stringValue(quiz.exam_type) === "PAST_EXAM" ? "PAST_EXAM" : "CHAPTER_QUIZ",
      );
    }

    return rows.filter((row) => !regionalQuizIds.has(stringValue(row.quiz_id))).map((row) => ({
      subject: subjectByCourse.get(stringValue(row.course_id)) ?? "",
      chapter: stringValue(row.chapter),
      score: numberValue(row.score),
      percentage: numberValue(row.percentage),
      masteryLevel: stringValue(row.mastery_level) as
        | "Excellent"
        | "Good"
        | "At-Risk",
      attempts: numberValue(row.attempts),
      lastAttemptAt: stringValue(row.last_attempt_at),
      examType: examTypeByQuiz.get(stringValue(row.quiz_id)) ?? "CHAPTER_QUIZ",
    }));
  }

  async createStudyPlan(authorId: string, input: StudyPlanInput): Promise<StudyPlan> {
    const grade = input.grade ?? 8;
    const days = normalizePlanDays(
      input.roadmapContent,
      input.durationDays,
      input.weakChapters,
    );
    const courseId = await this.courseId(input.subject, grade);
    const { data, error } = await this.db.from("study_plans").insert({
      student_user_id: input.studentUserId,
      teacher_id: input.teacherId ?? null,
      course_id: courseId,
      grade,
      subject: input.subject,
      title: input.title ?? `${input.durationDays}-day Grade 8 study plan`,
      title_am: input.titleAm ?? `የ${input.durationDays} ቀን የ8ኛ ክፍል የጥናት ዕቅድ`,
      duration_days: input.durationDays,
      weak_chapters: input.weakChapters,
      weak_topic: input.weakTopic ?? input.weakChapters.join(", "),
      weak_topic_am: input.weakTopicAmharic ?? null,
      days,
      roadmap_content: days,
      days_am: input.daysAmharic ?? [],
      attached_material_ids: input.attachedMaterialIds ?? [],
      attached_video_ids: input.attachedVideoIds ?? [],
      attached_quiz_ids: input.attachedQuizIds ?? [],
      teacher_note: input.guidance ?? "",
      teacher_note_am: input.guidanceAmharic ?? "",
      trigger_score: input.triggerScore ?? null,
      trigger_assessment: input.triggerAssessment ?? null,
      completed_days: [],
      assigned_by: authorId,
    }).select("*").single();
    if (error) this.fail(error, "learning-create-study-plan");
    return mapPlan(data as Row);
  }

  async listTeacherStudyPlans(teacherId: string): Promise<StudyPlan[]> {
    const { data, error } = await this.db.from("study_plans").select("*")
      .eq("teacher_id", teacherId).order("created_at", { ascending: false });
    if (error) this.fail(error, "learning-list-teacher-study-plans");
    return ((data ?? []) as Row[]).map(mapPlan);
  }

  async listStudyPlans(studentUserId: string): Promise<StudyPlan[]> {
    const { data, error } = await this.db.from("study_plans").select("*")
      .eq("student_user_id", studentUserId).order("created_at", { ascending: false });
    if (error) this.fail(error, "learning-list-study-plans");
    return ((data ?? []) as Row[]).map(mapPlan);
  }

  async getStudyPlan(planId: string): Promise<StudyPlan | null> {
    const { data, error } = await this.db.from("study_plans").select("*")
      .eq("id", planId).maybeSingle();
    if (error) this.fail(error, "learning-get-study-plan");
    return data ? mapPlan(data as Row) : null;
  }

  async updateStudyPlan(
    teacherId: string,
    planId: string,
    input: StudyPlanInput,
  ): Promise<StudyPlan> {
    const existing = await this.getStudyPlan(planId);
    if (!existing || existing.teacherId !== teacherId) {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    const grade = input.grade ?? existing.grade ?? 8;
    const days = normalizePlanDays(
      input.roadmapContent,
      input.durationDays,
      input.weakChapters,
      existing.completedDays,
    );
    const courseId = await this.courseId(input.subject, grade);
    const completedDays = existing.completedDays.filter(
      (day) => day <= input.durationDays,
    );
    const updatedDays = days.map((day) => ({
      ...day,
      completed: completedDays.includes(day.day),
    }));
    const { data, error } = await this.db.from("study_plans").update({
      student_user_id: input.studentUserId,
      course_id: courseId,
      grade,
      subject: input.subject,
      duration_days: input.durationDays,
      weak_chapters: input.weakChapters,
      weak_topic: input.weakTopic ?? input.weakChapters.join(", "),
      weak_topic_am: input.weakTopicAmharic ?? existing.weakTopicAmharic ?? null,
      days: updatedDays,
      roadmap_content: updatedDays,
      days_am: input.daysAmharic ?? existing.daysAmharic ?? [],
      attached_material_ids: input.attachedMaterialIds ?? [],
      attached_video_ids: input.attachedVideoIds ?? [],
      attached_quiz_ids: input.attachedQuizIds ?? [],
      teacher_note: input.guidance ?? existing.guidance ?? "",
      teacher_note_am: input.guidanceAmharic ?? existing.guidanceAmharic ?? "",
      trigger_score: input.triggerScore ?? existing.triggerScore ?? null,
      trigger_assessment: input.triggerAssessment ?? existing.triggerAssessment ?? null,
      completed_days: completedDays,
    }).eq("id", planId).eq("teacher_id", teacherId).select("*").single();
    if (error) this.fail(error, "learning-update-study-plan");
    return mapPlan(data as Row);
  }

  async deleteStudyPlan(teacherId: string, planId: string): Promise<void> {
    const { error } = await this.db.from("study_plans").delete()
      .eq("id", planId).eq("teacher_id", teacherId);
    if (error) this.fail(error, "learning-delete-study-plan");
  }

  async updateStudyPlanProgress(
    studentId: string,
    planId: string,
    input: StudyPlanProgressInput,
  ): Promise<StudyPlan> {
    const completedDays = input.completedDays;
    const existing = await this.getStudyPlan(planId);
    if (!existing || existing.studentUserId !== studentId) {
      throw new HttpError(404, "STUDY_PLAN_NOT_FOUND", "The study plan was not found.");
    }
    if (completedDays.some((day) => day < 1 || day > existing.durationDays)) {
      throw new HttpError(400, "STUDY_PLAN_DAY_INVALID", "A completed day is outside this plan.");
    }
    const days = existing.days.map((day) => ({
      ...day,
      completed: completedDays.includes(day.day),
    }));
    const { data, error } = await this.db.from("study_plans").update({
      completed_days: completedDays,
      days,
      roadmap_content: days,
    }).eq("id", planId).eq("student_user_id", studentId).select("*").single();
    if (error) this.fail(error, "learning-update-study-plan-progress");
    return mapPlan(data as Row);
  }

  async getParentDashboard(parentUserId: string): Promise<ParentLearningDashboard> {
    const { data: link, error: linkError } = await this.db.from("parent_student_links")
      .select("student_user_id").eq("parent_user_id", parentUserId).eq("status", "Active")
      .order("created_at", { ascending: false }).limit(1).maybeSingle();
    if (linkError) this.fail(linkError, "learning-parent-link");
    if (!link) throw new HttpError(404, "LINKED_STUDENT_NOT_FOUND", "No approved student link is available.");

    const studentId = stringValue((link as Row).student_user_id);
    const [userResult, profileResult, attempts, studyPlans] = await Promise.all([
      this.db.from("users").select("id,username,full_name").eq("id", studentId).eq("status", "Active").maybeSingle(),
      this.db.from("student_profiles").select("grade_section").eq("user_id", studentId).maybeSingle(),
      this.listQuizAttempts(studentId),
      this.listStudyPlans(studentId),
    ]);
    if (userResult.error) this.fail(userResult.error, "learning-parent-child");
    if (profileResult.error) this.fail(profileResult.error, "learning-parent-child-profile");
    if (!userResult.data) throw new HttpError(404, "LINKED_STUDENT_NOT_FOUND", "The linked student account is unavailable.");
    const child = userResult.data as Row;
    const profile = profileResult.data as Row | null;
    return {
      child: {
        id: stringValue(child.id),
        username: stringValue(child.username),
        fullName: stringValue(child.full_name),
        gradeSection: nullableString(profile?.grade_section),
      },
      attempts,
      studyPlans,
    };
  }

  async getCachedExplanation(questionId: string, language: Language): Promise<string | null> {
    const { data, error } = await this.db.from("question_explanations")
      .select("explanation").eq("question_id", questionId).eq("language", language).maybeSingle();
    if (error) this.fail(error, "learning-get-explanation-cache");
    return data ? stringValue((data as Row).explanation) : null;
  }

  async cacheExplanation(questionId: string, explanation: string, language: Language): Promise<void> {
    const { error } = await this.db.from("question_explanations").upsert({
      question_id: questionId,
      explanation,
      language,
      updated_at: new Date().toISOString(),
    }, { onConflict: "question_id,language" });
    if (error) this.fail(error, "learning-cache-explanation");
  }

  private fail(error: unknown, operation: string): never {
    const code =
      typeof error === "object" &&
      error !== null &&
      "code" in error &&
      typeof error.code === "string"
        ? error.code
        : undefined;
    const message =
      typeof error === "object" &&
      error !== null &&
      "message" in error &&
      typeof error.message === "string"
        ? error.message
        : "Unknown storage or database error.";
    console.error("Supabase learning operation failed", { operation, code, message });
    if (code === "23503") {
      throw new HttpError(404, "LEARNING_REFERENCE_NOT_FOUND", "A related learning record was not found.");
    }
    if (code === "23505") {
      throw new HttpError(409, "LEARNING_RECORD_EXISTS", "This learning record already exists.");
    }
    if (code === "PGRST116") {
      throw new HttpError(404, "LEARNING_RECORD_NOT_FOUND", "The requested learning record was not found.");
    }
    if (operation === "learning-upload-material") {
      throw new HttpError(503, "MATERIAL_STORAGE_UNAVAILABLE", `Material storage upload failed: ${message}`);
    }
    if (operation === "learning-create-material" || operation === "learning-update-material") {
      throw new HttpError(503, "MATERIAL_METADATA_UNAVAILABLE", `Material metadata save failed: ${message}`);
    }
    throw new HttpError(503, "LEARNING_DATABASE_UNAVAILABLE", "Learning data is temporarily unavailable.");
  }
}

function materialToRow(input: LearningMaterialInput) {
  const gradeLevel = Number(input.grade.match(/\d+/)?.[0]);
  const materialType = input.materialType ??
    (input.type === "Textbook" ? "textbook" :
      input.type === "Reference Book" ? "recommendation" :
        input.type === "PDF Notes" ? "pdf_note" : "word_note");
  const fileFormat = input.fileFormat ??
    (input.fileName?.toLowerCase().endsWith(".pdf") || input.type === "PDF Notes"
      ? "pdf"
      : input.fileName?.toLowerCase().endsWith(".docx") ? "docx" : "text");
  const contentJson = input.contentJson ?? (input.content
    ? {
        chapters: [{
          title: input.chapter,
          sections: [{ heading: input.title, body: input.content }],
        }],
      }
    : null);
  return {
    course_id: input.subject.trim(),
    chapter_id: input.chapterId?.trim() || null,
    grade_level: gradeLevel === 8 ? gradeLevel : null,
    title: input.title.trim(),
    type: input.type === "Past Exam" ? "past_exam" : input.type,
    subject: input.subject.trim(),
    grade: input.grade.trim(),
    chapter: input.chapter.trim(),
    exam_year: input.examYear?.trim() ||
      (input.type === "Past Exam" ? input.chapter.trim() : null),
    title_am: input.titleAm?.trim() || null,
    description_am: input.descriptionAm?.trim() || null,
    chapter_am: input.chapterAm?.trim() || null,
    content: input.content?.trim() || null,
    file_path: input.filePath?.trim() || null,
    file_url: input.fileUrl?.trim() || null,
    file_name: input.fileName?.trim() || null,
    file_size: input.fileSize ?? null,
    mime_type: input.mimeType?.trim() || null,
    book_category: input.bookCategory ?? null,
    author_or_source: input.authorOrSource?.trim() || "MAU Community School",
    material_type: materialType,
    file_format: fileFormat,
    content_json: contentJson,
    file_size_label: input.fileSize == null
      ? "Available in app"
      : `${(input.fileSize / (1024 * 1024)).toFixed(1)} MB`,
    is_published: input.isPublished ?? true,
    source_type: input.sourceType ?? null,
    video_url: input.videoUrl?.trim() || null,
    updated_at: new Date().toISOString(),
    upload_date: new Date().toISOString(),
  };
}

function questionToRow(input: LearningQuestionInput) {
  return {
    subject: input.subject.trim(),
    grade: input.grade.trim(),
    chapter: input.chapter.trim(),
    chapter_am: input.chapterAm?.trim() || null,
    prompt: input.prompt.trim(),
    prompt_am: input.promptAm?.trim() || null,
    options: input.options.map((option) => option.trim()),
    options_am: input.optionsAm?.map((option) => option.trim()) ?? null,
    correct_index: input.correctIndex,
    explanation: input.explanation?.trim() || null,
    updated_at: new Date().toISOString(),
  };
}

function quizQuestionToRow(input: QuizQuestionInput): Row {
  return {
    question_text: input.questionText.trim(),
    question_text_am: input.questionTextAm?.trim() || null,
    option_a: input.options[0].trim(),
    option_b: input.options[1].trim(),
    option_c: input.options[2].trim(),
    option_d: input.options[3].trim(),
    options_am: input.optionsAm?.map((option) => option.trim()) ?? null,
    correct_answer: input.correctAnswer,
    explanation: input.explanation?.trim() || null,
  };
}

function mapLearningQuiz(row: Row, course?: { subject: string; grade: string }): LearningQuiz {
  return {
    id: stringValue(row.quiz_id),
    courseId: stringValue(row.course_id),
    subject: course?.subject ?? "",
    teacherId: stringValue(row.teacher_id),
    grade: 8,
    examType: row.exam_type === "PAST_EXAM" ? "PAST_EXAM" : "CHAPTER_QUIZ",
    examYear: nullableString(row.exam_year),
    examMode: row.exam_mode === "mock_exam" || row.exam_mode === "regional_exam"
      ? row.exam_mode
      : "practice",
    isComprehensive: row.is_comprehensive === true,
    title: stringValue(row.title),
    titleAm: nullableString(row.title_am),
    chapter: stringValue(row.chapter),
    chapterAm: nullableString(row.chapter_am),
    durationMinutes: numberValue(row.duration_minutes),
    difficulty: row.difficulty === "Foundational" || row.difficulty === "Advanced"
      ? row.difficulty
      : "Standard",
    isPublished: row.is_published === true,
    createdAt: stringValue(row.created_at),
  };
}

function mapQuizQuestion(row: Row, includeAnswerKey: boolean): QuizQuestion {
  const options = [
    stringValue(row.option_a),
    stringValue(row.option_b),
    stringValue(row.option_c),
    stringValue(row.option_d),
  ] as [string, string, string, string];
  const optionsAm = stringArrayOrNull(row.options_am);
  return {
    id: stringValue(row.question_id),
    quizId: stringValue(row.quiz_id),
    questionText: stringValue(row.question_text),
    questionTextAm: nullableString(row.question_text_am),
    options,
    optionsAm: optionsAm && optionsAm.length === 4
      ? optionsAm as [string, string, string, string]
      : null,
    correctAnswer: includeAnswerKey ? answerKey(row.correct_answer) : null,
    explanation: nullableString(row.explanation),
  };
}

function mapLearningQuizResult(row: Row): LearningQuizResult {
  return {
    id: stringValue(row.result_id),
    studentId: stringValue(row.student_id),
    quizId: stringValue(row.quiz_id),
    score: numberValue(row.score),
    totalQuestions: numberValue(row.total_questions),
    percentage: numberValue(row.percentage),
    submittedAt: stringValue(row.submitted_at),
    answers: objectArray(row.answers).map((answer) => ({
      questionId: stringValue(answer.questionId),
      answer: nullableAnswerKey(answer.answer),
    })),
    review: objectArray(row.review).map((item) => ({
      questionId: stringValue(item.questionId),
      questionText: stringValue(item.questionText),
      questionTextAm: nullableString(item.questionTextAm),
      options: stringArray(item.options) as [string, string, string, string],
      optionsAm: stringArrayOrNull(item.optionsAm),
      correctAnswer: answerKey(item.correctAnswer),
      answer: nullableAnswerKey(item.answer),
      explanation: nullableString(item.explanation),
    })),
    studyPlan: null,
  };
}

function answerKey(value: unknown): QuizAnswerKey {
  if (value === "A" || value === "B" || value === "C" || value === "D") return value;
  throw new HttpError(503, "QUIZ_DATA_INVALID", "A stored quiz answer key is invalid.");
}

function nullableAnswerKey(value: unknown): QuizAnswerKey | null {
  return value == null ? null : answerKey(value);
}

function mapMaterial(row: Row): LearningMaterial {
  const gradeLevelValue = nullableNumber(row.grade_level);
  return {
    id: stringValue(row.id),
    materialId: nullableString(row.material_id) ?? stringValue(row.id),
    title: stringValue(row.title),
    titleAm: nullableString(row.title_am),
    descriptionAm: nullableString(row.description_am),
    chapterAm: nullableString(row.chapter_am),
    type: stringValue(row.type) === "past_exam"
      ? "Past Exam"
      : stringValue(row.type) as LearningMaterial["type"],
    subject: stringValue(row.subject),
    grade: stringValue(row.grade),
    chapter: stringValue(row.chapter),
    examYear: nullableString(row.exam_year),
    content: nullableString(row.content),
    filePath: nullableString(row.file_path),
    fileUrl: nullableString(row.file_url),
    fileName: nullableString(row.file_name),
    fileSize: nullableNumber(row.file_size),
    mimeType: nullableString(row.mime_type),
    bookCategory: nullableString(row.book_category) as LearningMaterial["bookCategory"],
    chapterId: nullableString(row.chapter_id),
    gradeLevel: gradeLevelValue === 8 ? 8 : null,
    authorOrSource: nullableString(row.author_or_source),
    materialType: nullableString(row.material_type) as LearningMaterial["materialType"],
    fileFormat: nullableString(row.file_format) as LearningMaterial["fileFormat"],
    contentJson: row.content_json && typeof row.content_json === "object"
      ? row.content_json as Record<string, unknown>
      : null,
    fileSizeLabel: nullableString(row.file_size_label),
    isPublished: row.is_published !== false,
    sourceType: nullableString(row.source_type) as LearningMaterial["sourceType"],
    videoUrl: nullableString(row.video_url),
    createdBy: stringValue(row.created_by),
    createdAt: stringValue(row.created_at),
    updatedAt: stringValue(row.updated_at),
  };
}

function mapStudentMaterialProgress(row: Row): StudentMaterialProgress {
  return {
    id: stringValue(row.id),
    studentId: stringValue(row.student_id),
    materialId: stringValue(row.material_id),
    lastChapterIndex: numberValue(row.last_chapter_index),
    progressPercent: numberValue(row.progress_percent),
    isCompleted: row.is_completed === true,
    lastReadAt: stringValue(row.last_read_at),
  };
}

function mapLearningVideo(row: Row): LearningVideo {
  const joined = Array.isArray(row.courses) ? row.courses[0] : row.courses;
  const course = joined && typeof joined === "object"
    ? joined as Row
    : {};
  return {
    id: stringValue(row.video_id),
    courseId: stringValue(row.course_id),
    subject: stringValue(course.course_name),
    teacherId: stringValue(row.teacher_id),
    grade: 8,
    chapter: stringValue(row.chapter),
    chapterAm: nullableString(row.chapter_am),
    title: stringValue(row.title),
    titleAm: nullableString(row.title_am),
    description: nullableString(row.description),
    descriptionAm: nullableString(row.description_am),
    videoUrl: stringValue(row.video_url),
    thumbnailUrl: stringValue(row.thumbnail_url),
    durationSeconds: nullableNumber(row.duration_seconds),
    createdAt: stringValue(row.created_at),
  };
}

function mapQuestion(row: Row): LearningQuestion {
  return {
    id: stringValue(row.id),
    subject: stringValue(row.subject),
    grade: stringValue(row.grade),
    chapter: stringValue(row.chapter),
    chapterAm: nullableString(row.chapter_am),
    prompt: stringValue(row.prompt),
    promptAm: nullableString(row.prompt_am),
    options: stringArray(row.options),
    optionsAm: stringArrayOrNull(row.options_am),
    correctIndex: numberValue(row.correct_index),
    explanation: nullableString(row.explanation),
    createdBy: stringValue(row.created_by),
    createdAt: stringValue(row.created_at),
    updatedAt: stringValue(row.updated_at),
  };
}

function mapAttempt(row: Row): QuizAttempt {
  return {
    id: stringValue(row.id),
    studentUserId: stringValue(row.student_user_id),
    subject: stringValue(row.subject),
    assessment: stringValue(row.assessment),
    assessmentAm: nullableString(row.assessment_am),
    score: numberValue(row.score),
    total: numberValue(row.total),
    percentage: numberValue(row.percentage),
    answers: objectArray(row.answers).map((answer) => ({
      questionId: stringValue(answer.questionId),
      answerIndex: numberValue(answer.answerIndex),
    })),
    review: objectArray(row.review).map((item) => ({
      questionId: stringValue(item.questionId),
      subject: stringValue(item.subject),
      chapter: stringValue(item.chapter),
      prompt: stringValue(item.prompt),
      options: stringArray(item.options),
      correctIndex: numberValue(item.correctIndex),
      answerIndex: numberValue(item.answerIndex),
      explanation: nullableString(item.explanation),
    })),
    completedAt: stringValue(row.completed_at),
    quizId: nullableString(row.quiz_id),
    chapter: nullableString(row.chapter),
    chapterAm: nullableString(row.chapter_am),
    examType: stringValue(row.exam_type) === "PAST_EXAM"
      ? "PAST_EXAM"
      : "CHAPTER_QUIZ",
    examYear: nullableString(row.exam_year),
    grade: row.grade == null || numberValue(row.grade) !== 8 ? null : 8,
    examMode: row.exam_mode === "mock_exam" || row.exam_mode === "regional_exam"
      ? row.exam_mode
      : "practice",
    releaseStatus: row.exam_mode === "regional_exam"
      ? row.release_status === "pending_release" ? "pending_release" : "published"
      : "released",
    publishedByAdminId: nullableString(row.published_by_admin_id) ??
      nullableString(row.released_by),
    publishedAt: nullableString(row.published_at) ?? nullableString(row.released_at),
    releasedBy: nullableString(row.released_by) ??
      nullableString(row.published_by_admin_id),
    releasedAt: nullableString(row.released_at) ?? nullableString(row.published_at),
  };
}

function isGrade8Section(value: string | null): boolean {
  return value !== null &&
    /^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(value);
}

function resultStatus(score: number, total: number): "Promoted" | "Needs Support" {
  return score * 2 >= total ? "Promoted" : "Needs Support";
}

function mapPlan(row: Row): StudyPlan {
  const completedDays = row.completed_days == null
    ? []
    : numberArray(row.completed_days);
  const dayRows = objectArray(row.roadmap_content);
  const roadmapRows = dayRows.length > 0 ? dayRows : objectArray(row.days);
  return {
    id: stringValue(row.id),
    studentUserId: stringValue(row.student_user_id),
    teacherId: nullableString(row.teacher_id),
    courseId: nullableString(row.course_id),
    grade: row.grade == null || numberValue(row.grade) !== 8 ? null : 8,
    subject: stringValue(row.subject),
    title: nullableString(row.title),
    titleAm: nullableString(row.title_am),
    durationDays: numberValue(row.duration_days) as 3 | 7,
    weakChapters: stringArray(row.weak_chapters),
    weakTopic: nullableString(row.weak_topic) ??
      stringArray(row.weak_chapters).join(", "),
    weakTopicAmharic: nullableString(row.weak_topic_am) || undefined,
    days: roadmapRows.map((day) => ({
      day: numberValue(day.day),
      chapter: stringValue(day.chapter),
      focus: nullableString(day.focus) ?? stringValue(day.chapter),
      tasks: stringArray(day.tasks),
      completed: day.completed === true ||
        completedDays.includes(numberValue(day.day)),
    })),
    attachedMaterialIds: stringArray(row.attached_material_ids),
    attachedVideoIds: stringArray(row.attached_video_ids),
    attachedQuizIds: stringArray(row.attached_quiz_ids),
    completedDays,
    assignedBy: stringValue(row.assigned_by),
    createdAt: stringValue(row.created_at),
    guidance: nullableString(row.teacher_note) ?? "",
    guidanceAmharic: nullableString(row.teacher_note_am) || undefined,
    daysAmharic: objectArray(row.days_am).map((day) => ({
      day: numberValue(day.day),
      chapter: stringValue(day.chapter),
      focus: nullableString(day.focus) ?? stringValue(day.chapter),
      tasks: stringArray(day.tasks),
      completed: day.completed === true || completedDays.includes(numberValue(day.day)),
    })),
    triggerScore: nullableNumber(row.trigger_score),
    triggerAssessment: nullableString(row.trigger_assessment),
  };
}

function createPlanDays(duration: 3 | 7, chapters: string[]): StudyPlanDay[] {
  const intensive = [
    {
      focus: "Concept & Textbook Study",
      tasks: ["Read and summarize the chapter's key concepts", "Work through two textbook examples"],
    },
    {
      focus: "Video Lesson & Guided Notes",
      tasks: ["Watch the chapter video lesson", "Write guided notes and list one question"],
    },
    {
      focus: "Mistake Remediation & Mastery Retake",
      tasks: ["Explain each missed question and correct the mistake", "Retake the chapter quiz and aim for at least 50%"],
    },
  ];
  const detailed = [
    {
      focus: "Concept & Textbook Study • Concept Map",
      tasks: ["Read the chapter opening and define its key terms", "Draw a concept map from the textbook"],
    },
    {
      focus: "Concept & Textbook Study • Textbook Practice",
      tasks: ["Study worked examples in the chapter", "Solve three end-of-section exercises"],
    },
    {
      focus: "Video Lesson & Guided Notes • Video Lesson",
      tasks: ["Watch the chapter tutorial", "Note the steps used in one example"],
    },
    {
      focus: "Video Lesson & Guided Notes • Guided Notes",
      tasks: ["Revisit the video and complete guided notes", "Summarize the lesson without looking"],
    },
    {
      focus: "Mistake Remediation • Mistake Review",
      tasks: ["Open missed questions and use Explain This", "Rewrite the correct reasoning in your own words"],
    },
    {
      focus: "Mistake Remediation • Targeted Remediation",
      tasks: ["Practice questions from the weakest subtopic", "Check and explain every incorrect answer"],
    },
    {
      focus: "Mastery Retake Checkpoint",
      tasks: ["Retake the chapter quiz or past exam", "Reach at least 50% and revisit any remaining gaps"],
    },
  ];
  const phases = duration === 3 ? intensive : detailed;
  return Array.from({ length: duration }, (_, index) => {
    const chapter = chapters[index % chapters.length];
    const phase = phases[index];
    return {
      day: index + 1,
      chapter,
      focus: phase.focus,
      tasks: phase.tasks,
      completed: false,
    };
  });
}

function normalizePlanDays(
  roadmapContent: StudyPlanDay[] | undefined,
  duration: 3 | 7,
  chapters: string[],
  completedDays: number[] = [],
): StudyPlanDay[] {
  const generated = createPlanDays(duration, chapters);
  const provided = roadmapContent?.length === duration
    ? roadmapContent
    : generated;
  return provided.map((day, index) => {
    const phase = generated[index];
    const customFocus = day.focus.trim();
    return {
      day: index + 1,
      chapter: day.chapter || phase.chapter,
      focus: !customFocus || customFocus === phase.focus ||
          customFocus.startsWith(`${phase.focus} •`)
        ? customFocus || phase.focus
        : `${phase.focus} • ${customFocus}`,
      tasks: [...new Set([...phase.tasks, ...day.tasks])].slice(0, 8),
      completed: completedDays.includes(index + 1),
    };
  });
}

function stringValue(value: unknown): string {
  return typeof value === "string" ? value : "";
}

function nullableString(value: unknown): string | null {
  return typeof value === "string" ? value : null;
}

function nullableNumber(value: unknown): number | null {
  if (typeof value === "number") return value;
  return value == null ? null : Number(value) || null;
}

function isMissingFile(error: unknown): boolean {
  return error instanceof Error &&
    "code" in error &&
    (error as NodeJS.ErrnoException).code === "ENOENT";
}

function numberValue(value: unknown): number {
  return typeof value === "number" ? value : Number(value) || 0;
}

function stringArray(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((item): item is string => typeof item === "string") : [];
}

function stringArrayOrNull(value: unknown): string[] | null {
  return Array.isArray(value)
    ? value.filter((item): item is string => typeof item === "string")
    : null;
}

function numberArray(value: unknown): number[] {
  return Array.isArray(value)
    ? value.filter((item): item is number => typeof item === "number")
    : [];
}

function objectArray(value: unknown): Row[] {
  return Array.isArray(value)
    ? value.filter((item): item is Row => typeof item === "object" && item !== null)
    : [];
}
