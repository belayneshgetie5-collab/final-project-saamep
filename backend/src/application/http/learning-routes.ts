import { createReadStream, createWriteStream } from "node:fs";
import { unlink } from "node:fs/promises";
import { randomUUID } from "node:crypto";
import os from "node:os";
import path from "node:path";
import { pipeline } from "node:stream/promises";
import { Request, RequestHandler, Router } from "express";
import Busboy from "@fastify/busboy";
import { HttpError } from "../../domain/errors";
import {
  localizeLearningContent,
  localizeMessage,
  localizeStudyPlan,
  localizeStudyPlans,
  selectLanguage,
} from "../../domain/language";
import {
  GRADE_8_SUBJECTS,
  LearningMaterial,
  LearningQuiz,
  LearningVideo,
} from "../../domain/learning-models";
import {
  learningMaterialFilterSchema,
  learningMaterialSchema,
  learningQuestionSchema,
  learningQuizExplanationSchema,
  learningQuizFilterSchema,
  learningQuizSchema,
  learningQuizSubmissionSchema,
  learningQuizUpdateSchema,
  learningVideoFilterSchema,
  learningVideoSchema,
  materialUploadSchema,
  materialLinkSchema,
  parseBody,
  parseQuizBody,
  parentLinkRequestSchema,
  questionExplanationSchema,
  quizQuestionSchema,
  quizAttemptSchema,
  studentProfileUpdateSchema,
  studentSecurityQuestionSchema,
  studyPlanSchema,
  studyPlanIdSchema,
  studyPlanProgressSchema,
  studentBookFilterSchema,
  studentSubjectContentFilterSchema,
  studentExamFilterSchema,
  studentExamUnlockSchema,
  studentExamSubmissionSchema,
  studentMaterialProgressSchema,
  teacherAnalyticsFilterSchema,
} from "../../domain/validation";

const HOUR = 60 * 60;

export function createLearningRouter(
  rateLimit: (action: string, limit: number, windowSeconds: number) => RequestHandler,
  requireIdentity: RequestHandler,
): Router {
  const router = Router();
  router.use((req, res, next) => {
    const originalJson = res.json.bind(res);
    res.json = ((body?: unknown) => originalJson(localizeLearningContent(
      body,
      selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage),
    ))) as typeof res.json;
    next();
  });

  router.get(
    "/student/exams",
    rateLimit("student-exam-papers", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(studentExamFilterSchema, req.query);
        res.setHeader("Cache-Control", "private, no-store");
        res.status(200).json(await res.locals.learningService.listStudentExams(
          requireUid(req),
          filter.examMode,
          filter.examYear,
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/student/exams/:examId/unlock",
    rateLimit("student-exam-unlock", 20, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentExamUnlockSchema, req.body);
        res.setHeader("Cache-Control", "private, no-store");
        res.status(200).json(await res.locals.learningService.unlockStudentExam(
          requireUid(req),
          req.params.examId,
          input,
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/student/exams/:examId/submit",
    rateLimit("student-exam-submit", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentExamSubmissionSchema, req.body);
        res.status(201).json(await res.locals.learningService.submitStudentExam(
          requireUid(req),
          req.params.examId,
          input.sessionToken,
          input.answers,
          selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage),
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/results",
    rateLimit("student-regional-results", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, no-store");
        res.status(200).json(
          await res.locals.learningService.getStudentRegionalResults(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/subjects/:courseId/materials",
    rateLimit("student-books-list", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(studentBookFilterSchema, req.query);
        const subject = subjectForCourseId(req.params.courseId);
        res.status(200).json(
          await res.locals.learningService.listStudentBooks(
            requireUid(req),
            subject,
            filter,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/materials/:materialId",
    rateLimit("student-book-detail", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.learningService.getStudentBook(
            requireUid(req),
            req.params.materialId,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/materials/:materialId/download",
    rateLimit("student-book-download", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const result = await res.locals.learningService.getStudentBookDownload(
          requireUid(req),
          req.params.materialId,
        );
        if (result.downloadUrl) {
          const absoluteUrl = result.downloadUrl.startsWith("/")
            ? `${req.protocol}://${req.get("host")}${result.downloadUrl}`
            : result.downloadUrl;
          res.redirect(302, absoluteUrl);
          return;
        }
        res.status(200)
          .type("application/json")
          .setHeader("Content-Disposition", `attachment; filename="${result.fileName.replace(/["\\\r\n]/g, "_")}"`)
          .json({
            contentType: result.contentType,
            contentJson: result.contentJson,
          });
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/student/materials/:materialId/progress",
    rateLimit("student-book-progress", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentMaterialProgressSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.updateStudentBookProgress(
            requireUid(req),
            req.params.materialId,
            input,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    ["/profile", "/student/profile"],
    rateLimit("student-profile-read", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.authService.getStudentProfile(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    ["/profile", "/student/profile"],
    rateLimit("student-profile-update", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentProfileUpdateSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateStudentProfile(
            requireUid(req),
            input,
          ),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/security-question",
    rateLimit("student-security-question-update", 10, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentSecurityQuestionSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateStudentSecurityQuestion(
            requireUid(req),
            input,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    ["/subjects", "/student/subjects"],
    rateLimit("student-subject-catalog", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.learningService.getStudentSubjectCatalog(requireUid(req)),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/subjects/:courseId/content",
    rateLimit("student-subject-content", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(studentSubjectContentFilterSchema, req.query);
        const uid = requireUid(req);
        const subject = subjectForCourseId(req.params.courseId);
        const isBookType = [
          "textbook",
          "recommendation",
          "pdf_note",
          "word_note",
          "pdf",
          "word",
        ].includes(filter.type ?? "");
        const books: LearningMaterial[] = isBookType || filter.type == null
          ? await res.locals.learningService.listStudentBooks(uid, subject, {
              type: filter.type === "pdf" ? "pdf_note" :
                filter.type === "word" ? "word_note" : filter.type,
              chapterId: filter.chapterId,
            })
          : [];
        const [quizzes, pastExams, videos]: [
          LearningQuiz[],
          LearningQuiz[],
          LearningVideo[],
        ] = await Promise.all([
          filter.type == null || filter.type === "quiz" ||
              filter.type === "chapter_quiz"
            ? res.locals.learningService.listQuizzes(uid, {
                subject,
                examType: "CHAPTER_QUIZ",
              })
            : Promise.resolve([]),
          filter.type == null || filter.type === "past_exam"
            ? res.locals.learningService.listQuizzes(uid, {
                subject,
                examType: "PAST_EXAM",
              })
            : Promise.resolve([]),
          res.locals.learningService.listVideos(uid, { subject }),
        ]);
        const filteredPastExams = filter.year
          ? pastExams.filter((exam) => exam.examYear === filter.year)
          : pastExams;
        const chapters = {
          books: groupByChapter(books),
          quizzes: groupByChapter(quizzes),
          pastExams: groupByChapter(filteredPastExams),
          videos: groupByChapter(videos),
        };
        res.status(200).json({
          subject,
          books,
          quizzes,
          past_exams: filteredPastExams,
          videos,
          chapters,
        });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    ["/analytics", "/student/analytics"],
    rateLimit("student-analytics", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.learningService.getStudentAnalytics(requireUid(req)),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/subjects/:courseId/materials",
    rateLimit("student-subject-materials", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const subject = subjectForCourseId(req.params.courseId);
        res.status(200).json(
          await res.locals.learningService.listMaterials(requireUid(req), { subject }),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/subjects/:courseId/quizzes",
    rateLimit("student-subject-quizzes", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const subject = subjectForCourseId(req.params.courseId);
        res.status(200).json(
          await res.locals.learningService.listQuizzes(requireUid(req), {
            subject,
            examType: "CHAPTER_QUIZ",
          }),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/subjects/:courseId/past-exams",
    rateLimit("student-subject-past-exams", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const subject = subjectForCourseId(req.params.courseId);
        res.status(200).json(
          await res.locals.learningService.listQuizzes(requireUid(req), {
            subject,
            examType: "PAST_EXAM",
          }),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/subjects/:courseId/videos",
    rateLimit("student-subject-videos", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const subject = subjectForCourseId(req.params.courseId);
        res.status(200).json(
          await res.locals.learningService.listVideos(requireUid(req), { subject }),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(  "/videos",
  rateLimit("learning-list-videos", 120, HOUR),
  requireIdentity,
  async (req, res, next) => {
    try {
      const filter = parseBody(learningVideoFilterSchema, req.query);
      res.setHeader("Cache-Control", "private, max-age=300");
      res.status(200).json(
        await res.locals.learningService.listVideos(requireUid(req), filter),
      );
    } catch (error) {
      next(error);
    }
  },
  );

  router.post(
  "/videos",
  rateLimit("learning-create-video", 30, HOUR),
  requireIdentity,
  async (req, res, next) => {
    try {
      const input = parseBody(learningVideoSchema, req.body);
      res.status(201).json(
        await res.locals.learningService.createVideo(requireUid(req), input),
      );
    } catch (error) {
      next(error);
    }
  },
  );

  router.put(
  "/videos/:id",
  rateLimit("learning-update-video", 30, HOUR),
  requireIdentity,
  async (req, res, next) => {
    try {
      const input = parseBody(learningVideoSchema, req.body);
      res.status(200).json(
        await res.locals.learningService.updateVideo(
          requireUid(req),
          req.params.id,
          input,
        ),
      );
    } catch (error) {
      next(error);
    }
  },
  );

  router.delete(
  "/videos/:id",
  rateLimit("learning-delete-video", 30, HOUR),
  requireIdentity,
  async (req, res, next) => {
    try {
      await res.locals.learningService.deleteVideo(
        requireUid(req),
        req.params.id,
      );
      res.status(204).end();
    } catch (error) {
      next(error);
    }
  },
  );

  router.get("/materials/local-files/:filename", async (req, res, next) => {
    const filename = req.params.filename;
    if (!/^[a-zA-Z0-9._-]+$/.test(filename)) {
      const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
      res.status(400).json({ error: { code: "INVALID_FILE_NAME", message: localizeMessage("INVALID_FILE_NAME", "Invalid material file name.", language) } });
      return;
    }
    const filePath = path.resolve(process.cwd(), "uploads", "materials", filename);
    const stream = createReadStream(filePath);
    stream.on("error", next);
    res.setHeader("Content-Type", contentTypeFor(filename));
    const requestedName =
      typeof req.query.downloadName === "string"
        ? req.query.downloadName
        : filename;
    const downloadName = requestedName.replace(/[/\\\r\n"]/g, "_");
    const isWordDocument = /\.(?:doc|docx)$/i.test(filename);
    const disposition = isWordDocument ? "attachment" : "inline";
    const asciiName = downloadName.replace(/[^\x20-\x7e]/g, "_");
    const encodedName = encodeURIComponent(downloadName).replace(
      /[!'()*]/g,
      (character) =>
        `%${character.charCodeAt(0).toString(16).toUpperCase()}`,
    );
    res.setHeader(
      "Content-Disposition",
      `${disposition}; filename="${asciiName}"; filename*=UTF-8''${encodedName}`,
    );
    stream.pipe(res);
  });

  router.get(
    "/settings",
    rateLimit("learning-settings", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.learningService.getAtRiskThreshold(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/materials",
    rateLimit("learning-list-materials", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(learningMaterialFilterSchema, req.query);
        res.status(200).json(await res.locals.learningService.listMaterials(requireUid(req), filter));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/materials/upload",
    rateLimit("learning-material-upload", 20, HOUR),
    requireIdentity,
    async (req, res, next) => {
      let multipart: MultipartMaterial | undefined;
      try {
        multipart = await readMultipartMaterial(req);
        const input = parseBody(materialUploadSchema, normalizeMaterialFields(multipart.fields));
        if (!multipart.file) {
          throw new HttpError(400, "MATERIAL_FILE_REQUIRED", "Choose a PDF, DOC, or DOCX file.");
        }
        const material = await res.locals.learningService.uploadMaterial(
          requireUid(req),
          input,
          multipart.file,
        );
        res.status(201).json({ success: true, material });
      } catch (error) {
        next(error);
      } finally {
        await removeTemporaryUpload(multipart?.file?.temporaryPath);
      }
    },
  );

  router.post(
    "/materials/link",
    rateLimit("learning-material-link", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const normalized = normalizeMaterialFields(req.body);
        const { url, ...input } = parseBody(materialLinkSchema, normalized);
        const material = await res.locals.learningService.linkMaterial(
          requireUid(req),
          input,
          url,
        );
        res.status(201).json({ success: true, material });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/materials/:id/download",
    rateLimit("learning-material-download", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const url = await res.locals.learningService.createMaterialDownload(requireUid(req), req.params.id);
        const absoluteUrl = url.startsWith("/")
          ? `${req.protocol}://${req.get("host")}${url}`
          : url;
        res.status(200).json({ url: absoluteUrl });
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/materials",
    rateLimit("learning-create-material", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(learningMaterialSchema, req.body);
        res.status(201).json(await res.locals.learningService.createMaterial(requireUid(req), input));
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/materials/:id",
    rateLimit("learning-update-material", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      let multipart: MultipartMaterial | undefined;
      try {
        if (req.header("content-type")?.toLowerCase().startsWith("multipart/form-data")) {
          multipart = await readMultipartMaterial(req);
          const input = parseBody(materialUploadSchema, normalizeMaterialFields(multipart.fields));
          if (!multipart.file) {
            throw new HttpError(400, "MATERIAL_FILE_REQUIRED", "Choose a PDF, DOC, or DOCX file.");
          }
          const material = await res.locals.learningService.uploadMaterial(
            requireUid(req),
            input,
            multipart.file,
            req.params.id,
          );
          res.status(200).json({ success: true, material });
          return;
        }
        if (typeof req.body?.url === "string") {
          const { url, ...input } = parseBody(
            materialLinkSchema,
            normalizeMaterialFields(req.body),
          );
          const material = await res.locals.learningService.linkMaterial(
            requireUid(req),
            input,
            url,
            req.params.id,
          );
          res.status(200).json({ success: true, material });
          return;
        }
        const input = parseBody(learningMaterialSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.updateMaterial(requireUid(req), req.params.id, input),
        );
      } catch (error) {
        next(error);
      } finally {
        await removeTemporaryUpload(multipart?.file?.temporaryPath);
      }
    },
  );

  router.delete(
    "/materials/:id",
    rateLimit("learning-delete-material", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.deleteMaterial(requireUid(req), req.params.id);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json({
          message: localizeMessage("MATERIAL_DELETED", "File Deleted Successfully", language),
        });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/questions",
    rateLimit("learning-list-questions", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(learningMaterialFilterSchema, req.query);
        res.status(200).json(await res.locals.learningService.listQuestions(requireUid(req), filter));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/quiz-questions",
    rateLimit("learning-list-quiz-questions", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(learningMaterialFilterSchema, req.query);
        res.status(200).json(
          await res.locals.learningService.listQuizQuestions(requireUid(req), filter),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/questions",
    rateLimit("learning-create-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(learningQuestionSchema, req.body);
        res.status(201).json(await res.locals.learningService.createQuestion(requireUid(req), input));
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/questions/:id",
    rateLimit("learning-update-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(learningQuestionSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.updateQuestion(requireUid(req), req.params.id, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.delete(
    "/questions/:id",
    rateLimit("learning-delete-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.deleteQuestion(requireUid(req), req.params.id);
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/quizzes",
    rateLimit("learning-list-quizzes", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseQuizBody(learningQuizFilterSchema, req.query);
        res.status(200).json(await res.locals.learningService.listQuizzes(requireUid(req), filter));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/quizzes",
    rateLimit("learning-create-quiz", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(learningQuizSchema, req.body);
        res.status(201).json(await res.locals.learningService.createLearningQuiz(requireUid(req), input));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    ["/quizzes/:quizId/questions", "/student/quizzes/:quizId"],
    rateLimit("learning-list-quiz-questions", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, no-cache, must-revalidate");
        res.status(200).json(
          await res.locals.learningService.listLearningQuizQuestions(requireUid(req), req.params.quizId),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/quizzes/:quizId/questions",
    rateLimit("learning-add-quiz-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(quizQuestionSchema, req.body);
        res.status(201).json(
          await res.locals.learningService.addLearningQuizQuestion(requireUid(req), req.params.quizId, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/quizzes/:quizId/questions/:questionId",
    rateLimit("learning-update-quiz-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(quizQuestionSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.updateLearningQuizQuestion(
            requireUid(req),
            req.params.quizId,
            req.params.questionId,
            input,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.delete(
    "/quizzes/:quizId/questions/:questionId",
    rateLimit("learning-delete-quiz-question", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.deleteLearningQuizQuestion(
          requireUid(req),
          req.params.quizId,
          req.params.questionId,
        );
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/quizzes/:quizId",
    rateLimit("learning-update-quiz", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(learningQuizUpdateSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.updateLearningQuiz(requireUid(req), req.params.quizId, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.delete(
    "/quizzes/:quizId",
    rateLimit("learning-delete-quiz", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.deleteLearningQuiz(requireUid(req), req.params.quizId);
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/quizzes/:quizId/submit", "/student/quizzes/:quizId/submit"],
    rateLimit("learning-submit-quiz-result", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(learningQuizSubmissionSchema, req.body);
        res.status(201).json(
          await res.locals.learningService.submitLearningQuiz(requireUid(req), req.params.quizId, input.answers),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/quizzes/questions/:questionId/explain", "/student/questions/:questionId/explain"],
    rateLimit("learning-explain-quiz-question", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseQuizBody(learningQuizExplanationSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.explainLearningQuizQuestion(
            requireUid(req),
            req.params.questionId,
            input.resultId,
            input.studentChoice,
            input.attemptId,
            selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage),
          ),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/quiz-attempts",
    rateLimit("learning-submit-quiz", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(quizAttemptSchema, req.body);
        res.status(201).json(await res.locals.learningService.submitQuiz(requireUid(req), input));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/quiz-attempts",
    rateLimit("learning-list-attempts", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(await res.locals.learningService.listAttempts(requireUid(req)));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/study-plans", "/teacher/study-plans"],
    rateLimit("learning-create-study-plan", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studyPlanSchema, req.body);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(201).json(localizeStudyPlan(
          await res.locals.learningService.createStudyPlan(requireUid(req), input),
          language,
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/study-plans",
    rateLimit("learning-list-study-plans", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(localizeStudyPlans(
          await res.locals.learningService.listStudyPlans(requireUid(req)),
          language,
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/student/study-plans",
    rateLimit("learning-list-study-plans", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(localizeStudyPlans(
          await res.locals.learningService.listStudyPlans(requireUid(req)),
          language,
        ));
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    ["/study-plans/:planId", "/teacher/study-plans/:planId"],
    rateLimit("learning-update-study-plan", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const planId = parseBody(studyPlanIdSchema, req.params.planId);
        const input = parseBody(studyPlanSchema, req.body);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(
          localizeStudyPlan(await res.locals.learningService.updateStudyPlan(
            requireUid(req), planId, input,
          ), language),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.delete(
    ["/study-plans/:planId", "/teacher/study-plans/:planId"],
    rateLimit("learning-delete-study-plan", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const planId = parseBody(studyPlanIdSchema, req.params.planId);
        await res.locals.learningService.deleteStudyPlan(
          requireUid(req),
          planId,
        );
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/study-plans/:planId/progress",
    rateLimit("learning-update-study-plan-progress", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const planId = parseBody(studyPlanIdSchema, req.params.planId);
        const input = parseBody(studyPlanProgressSchema, req.body);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(
          localizeStudyPlan(await res.locals.learningService.updateStudyPlanProgress(
            requireUid(req),
            planId,
            input.completedDays,
          ), language),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.patch(
    ["/study-plans/:planId/progress", "/student/study-plans/:planId/progress"],
    rateLimit("learning-update-study-plan-progress", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const planId = parseBody(studyPlanIdSchema, req.params.planId);
        const input = parseBody(studyPlanProgressSchema, req.body);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(
          localizeStudyPlan(await res.locals.learningService.updateStudyPlanProgress(
            requireUid(req),
            planId,
            input.completedDays,
          ), language),
        );

      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent/children",
    rateLimit("learning-parent-children", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.learningService.getParentChildren(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent/children/:studentId/progress",
    rateLimit("learning-parent-child-progress", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const studentId = parseBody(studyPlanIdSchema, req.params.studentId);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        const dashboard = await res.locals.learningService.getParentChildProgress(
          requireUid(req),
          studentId,
        );
        const localizedDashboard = localizeLearningContent(dashboard, language);
        res.status(200).json(
          {
            ...localizedDashboard,
            studyPlans: localizeStudyPlans(dashboard.studyPlans, language),
          },
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent/children/:studentId/results",
    rateLimit("learning-parent-child-results", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, no-store");
        res.status(200).json(
          await res.locals.learningService.getParentStudentRegionalResults(
            requireUid(req),
            req.params.studentId,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent/children/:studentId/study-plans",
    rateLimit("learning-parent-child-study-plans", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const studentId = parseBody(studyPlanIdSchema, req.params.studentId);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json(
          localizeStudyPlans(await res.locals.learningService.getParentChildStudyPlans(
            requireUid(req),
            studentId,
          ), language),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent-dashboard",
    rateLimit("learning-parent-dashboard", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(await res.locals.learningService.getParentDashboard(requireUid(req)));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/parent-student-links", "/parent/link-request"],
    rateLimit("learning-parent-link-request", 20, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(parentLinkRequestSchema, req.body);
        res.status(201).json(
          await res.locals.learningService.requestParentLink(requireUid(req), input.studentUsername),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/analytics",
    rateLimit("learning-teacher-analytics", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(teacherAnalyticsFilterSchema, req.query);
        res.setHeader("Cache-Control", "private, max-age=30");
        res.status(200).json(
          await res.locals.learningService.getTeacherAnalytics(
            requireUid(req),
            filter,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/study-plan-queue",
    rateLimit("learning-teacher-study-plan-queue", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, max-age=30");
        res.status(200).json(
          await res.locals.learningService.getTeacherStudyPlanQueue(
            requireUid(req),
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/contribution-summary",
    rateLimit("learning-teacher-contribution-summary", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, max-age=30");
        res.status(200).json(
          await res.locals.learningService.getTeacherContributionSummary(
            requireUid(req),
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/students",
    rateLimit("learning-teacher-students", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, max-age=30");
        res.status(200).json(
          await res.locals.learningService.getTeacherStudents(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/students/:studentId/performance",
    rateLimit("learning-teacher-student-performance", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.setHeader("Cache-Control", "private, max-age=30");
        res.status(200).json(
          await res.locals.learningService.getTeacherStudentPerformance(
            requireUid(req),
            req.params.studentId,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/teacher/performance",
    rateLimit("learning-teacher-performance", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(await res.locals.learningService.getTeacherPerformance(requireUid(req)));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/questions/:questionId/explanation",
    rateLimit("learning-question-explanation", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(questionExplanationSchema, req.body);
        res.status(200).json(
          await res.locals.learningService.explainMissedQuestion(
            requireUid(req),
            input.attemptId,
            req.params.questionId,
            input.studentChoice,
            selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage),
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  return router;
}

function requireUid(req: Request): string {
  const uid = req.firebaseUid;
  if (!uid) throw new HttpError(401, "UNAUTHENTICATED", "Sign in to continue.");
  return uid;
}

function groupByChapter<T extends { chapter: string }>(
  items: T[],
): Record<string, T[]> {
  return items.reduce<Record<string, T[]>>((groups, item) => {
    const chapter = item.chapter.trim() || "Other";
    const group = groups[chapter] ?? (groups[chapter] = []);
    group.push(item);
    return groups;
  }, {});
}

function subjectForCourseId(courseId: string): string {
  const normalized = courseId;
  const match = GRADE_8_SUBJECTS.find((subject) => {
    if (subject === normalized) return true;
    const slug = subject === "ሕብረተሰብ"
      ? "social-studies"
      : subject === "አማርኛ"
        ? "amharic"
        : subject.toLowerCase().replace(/\s+/g, "-");
    return normalized === slug || normalized === `grade-8-${slug}`;
  });
  if (!match) {
    throw new HttpError(404, "SUBJECT_NOT_FOUND", "This subject is not available.");
  }
  return match;
}

const MAX_UPLOAD_BYTES = 100 * 1024 * 1024;
const MAX_MULTIPART_BYTES = MAX_UPLOAD_BYTES + 1024 * 1024;
const MAX_MULTIPART_FIELD_BYTES = 16 * 1024;

interface MultipartMaterial {
  fields: Record<string, string>;
  file?: { originalName: string; temporaryPath: string; size: number };
}

async function readMultipartMaterial(req: Request): Promise<MultipartMaterial> {
  const contentType = req.header("content-type") ?? "";
  if (!/multipart\/form-data\s*;/i.test(contentType)) {
    throw new HttpError(400, "MULTIPART_REQUIRED", "Use multipart/form-data for material uploads.");
  }

  const declaredLength = Number(req.header("content-length") ?? 0);
  if (declaredLength > MAX_MULTIPART_BYTES) {
    throw new HttpError(413, "UPLOAD_TOO_LARGE", "Material uploads cannot exceed 100 MB.");
  }
  return new Promise((resolve, reject) => {
    const fields: Record<string, string> = {};
    let file: MultipartMaterial["file"];
    let fileWrite: Promise<void> | undefined;
    let parser: ReturnType<typeof Busboy>;
    let totalBytes = 0;
    let settled = false;
    let fileCount = 0;

    const cleanPartialUpload = async () => {
      if (!file?.temporaryPath) return;
      await fileWrite?.catch(() => undefined);
      try {
        await unlink(file.temporaryPath);
      } catch (error) {
        if (!isMissingFile(error)) console.error("Temporary material cleanup failed", error);
      }
    };
    const fail = (error: unknown) => {
      if (settled) return;
      settled = true;
      req.unpipe(parser);
      parser.destroy();
      req.resume();
      void cleanPartialUpload().finally(() => reject(error));
    };

    try {
      parser = Busboy({
        headers: { ...req.headers, "content-type": contentType },
        limits: {
          fileSize: MAX_UPLOAD_BYTES,
          fieldSize: MAX_MULTIPART_FIELD_BYTES,
          fields: 20,
          files: 1,
          parts: 21,
        },
      });
    } catch {
      reject(new HttpError(400, "MULTIPART_INVALID", "Malformed multipart request."));
      return;
    }

    parser.on("file", (fieldName, stream, fileName) => {
      fileCount += 1;
      if (fieldName !== "file" || !fileName || fileCount > 1) {
        stream.resume();
        if (fileCount > 1) fail(new HttpError(400, "MULTIPLE_FILES", "Upload one material file at a time."));
        return;
      }
      const temporaryPath = path.join(os.tmpdir(), `saamep-material-${randomUUID()}`);
      file = { originalName: path.basename(fileName), temporaryPath, size: 0 };
      stream.on("limit", () => {
        fail(new HttpError(413, "UPLOAD_TOO_LARGE", "Material uploads cannot exceed 100 MB."));
      });
      fileWrite = pipeline(stream, createWriteStream(temporaryPath, { flags: "wx" }))
        .then(() => {
          if (file) {
            file.size = stream.bytesRead;
            if (stream.truncated) {
              fail(new HttpError(413, "UPLOAD_TOO_LARGE", "Material uploads cannot exceed 100 MB."));
            }
          }
        })
        .catch(fail);
    });
    parser.on("field", (name, value, _nameTruncated, valueTruncated) => {
      if (valueTruncated) {
        fail(new HttpError(400, "MULTIPART_FIELD_TOO_LARGE", "Material fields are too large."));
        return;
      }
      fields[name] = value;
    });
    parser.on("fieldsLimit", () => {
      fail(new HttpError(400, "MULTIPART_INVALID", "Too many material fields."));
    });
    parser.on("filesLimit", () => {
      fail(new HttpError(400, "MULTIPLE_FILES", "Upload one material file at a time."));
    });
    parser.on("partsLimit", () => {
      fail(new HttpError(400, "MULTIPART_INVALID", "Too many multipart fields."));
    });
    parser.on("error", fail);
    parser.on("finish", () => {
      void (async () => {
        if (fileWrite) await fileWrite;
        if (settled) return;
        settled = true;
        resolve({ fields, file });
      })().catch(fail);
    });

    req.on("data", (chunk: Buffer) => {
      totalBytes += chunk.length;
      if (totalBytes > MAX_MULTIPART_BYTES) {
        const error = new HttpError(413, "UPLOAD_TOO_LARGE", "Material uploads cannot exceed 100 MB.");
        parser.destroy(error);
        fail(error);
      }
    });
    req.on("error", fail);
    req.pipe(parser);
  });
}

async function removeTemporaryUpload(temporaryPath?: string): Promise<void> {
  if (!temporaryPath) return;
  try {
    await unlink(temporaryPath);
  } catch (error) {
    if (!isMissingFile(error)) console.error("Temporary material cleanup failed", error);
  }
}

function isMissingFile(error: unknown): boolean {
  return typeof error === "object" && error !== null && "code" in error && error.code === "ENOENT";
}

function normalizeMaterialFields(value: unknown): Record<string, unknown> {
  if (typeof value !== "object" || value === null || Array.isArray(value)) return {};
  const fields = value as Record<string, unknown>;
  return {
    title: fields.title,
    titleAm: fields.title_am ?? fields.titleAm,
    descriptionAm: fields.description_am ?? fields.descriptionAm,
    type: fields.type,
    subject: fields.subject,
    grade: fields.grade,
    chapter: fields.chapter,
    chapterAm: fields.chapter_am ?? fields.chapterAm,
    examYear: fields.exam_year ?? fields.examYear,
    bookCategory: fields.book_category ?? fields.bookCategory,
    url: fields.url,
  };
}

function contentTypeFor(filename: string): string {
  const extension = path.extname(filename).toLowerCase();
  if (extension === ".pdf") return "application/pdf";
  if (extension === ".doc") return "application/msword";
  if (extension === ".docx") {
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  }
  return "application/octet-stream";
}
