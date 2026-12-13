import { Router, Request, Response, NextFunction, RequestHandler } from "express";
import { HttpError } from "../../domain/errors";
import { selectLanguage } from "../../domain/language";
import {
  adminUserFilterSchema,
  adminPasswordResetSchema,
  adminStudentFilterSchema,
  adminUserUpdateSchema,
  approvalSchema,
  userApprovalSchema,
  managedTeacherSchema,
  parentStudentLinkSchema,
  parseBody,
  platformSettingsSchema,
  resetConfirmationSchema,
  studentScoreSchema,
  studentScoresImportSchema,
  regionalResultFilterSchema,
  regionalResultsPublishSchema,
  regionalResultsUploadJsonSchema,
  regionalResultsUploadSchema,
} from "../../domain/validation";

const HOUR = 60 * 60;

export function createAdminRouter(
  rateLimit: (action: string, limit: number, windowSeconds: number) => RequestHandler,
  requireIdentity: RequestHandler,
): Router {
  const router = Router();

  router.get(
    "/regional-results",
    rateLimit("admin-regional-results", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.authorizeRegionalResultsAdmin(requireUid(req));
        const { lang: _lang, ...filterQuery } = req.query;
        const filter = parseBody(regionalResultFilterSchema, filterQuery);
        res.setHeader("Cache-Control", "private, no-store");
        res.status(200).json(
          await res.locals.learningService.listAdminRegionalResults(requireUid(req), {
            year: filter.year,
            subject: filter.subject,
            section: filter.section,
            releaseStatus: filter.release_status,
          }),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/regional-results/publish",
    rateLimit("admin-publish-regional-results", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.authorizeRegionalResultsAdmin(requireUid(req));
        const input = parseBody(regionalResultsPublishSchema, req.body);
        const messageLanguage = selectLanguage(
          req.query.lang,
          req.header("accept-language"),
          res.locals.preferredLanguage,
        );
        res.status(200).json(
          await res.locals.learningService.publishAdminRegionalResults(
            requireUid(req),
            input,
            messageLanguage,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/regional-results/upload",
    rateLimit("admin-upload-regional-results", 10, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.learningService.authorizeRegionalResultsAdmin(requireUid(req));
        const parsed = typeof req.body === "string"
          ? req.body
          : parseBody(regionalResultsUploadJsonSchema, req.body);
        const rows = typeof parsed === "string"
          ? parseRegionalResultsCsv(parsed)
          : Array.isArray(parsed)
            ? parsed
            : "csv" in parsed
              ? parseRegionalResultsCsv(parsed.csv)
              : "records" in parsed
                ? parsed.records
                : [parsed];
        const validated = parseBody(regionalResultsUploadSchema, rows);
        const messageLanguage = selectLanguage(
          req.query.lang,
          req.header("accept-language"),
          res.locals.preferredLanguage,
        );
        res.status(201).json(
          await res.locals.learningService.uploadAdminRegionalResults(
            requireUid(req),
            validated,
            messageLanguage,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/students",
    rateLimit("admin-list-students", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(adminStudentFilterSchema, req.query);
        res.status(200).json(
          await res.locals.adminService.listStudents(requireUid(req), filter),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/students/export",
    rateLimit("admin-export-students", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        const { lang: _lang, ...filterQuery } = req.query;
        const filter = parseBody(adminStudentFilterSchema, filterQuery);
        const csv = await res.locals.adminService.exportStudentsCsv(
          requireUid(req),
          filter,
          language,
        );
        res
          .status(200)
          .type("text/csv; charset=utf-8")
          .attachment("saamep-grade-8-students.csv")
          .send(csv);
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/analytics",
    rateLimit("admin-analytics", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(await res.locals.adminService.getAnalytics(requireUid(req)));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/health",
    rateLimit("admin-health", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const status = await res.locals.adminService.getDatabaseStatus(requireUid(req));
        res.status(200).json({
          status: status.status,
          databaseName: status.databaseName,
          serverTime: status.serverTime,
        });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/users",
    rateLimit("admin-list-users", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const filter = parseBody(adminUserFilterSchema, req.query);
        res.status(200).json(await res.locals.adminService.listUsers(requireUid(req), filter));
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/users", "/teachers"],
    rateLimit("admin-create-user", 10, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(managedTeacherSchema, req.body);
        const teacher = await res.locals.adminService.createTeacher(requireUid(req), input);
        res.status(201).json(teacher);
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/users/:userId",
    rateLimit("admin-update-user", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const changes = parseBody(adminUserUpdateSchema, req.body);
        res.status(200).json(
          await res.locals.adminService.updateUser(
            requireUid(req),
            req.params.userId,
            changes,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/users/:userId/password-reset", "/teachers/:userId/reset-password"],
    rateLimit("admin-password-reset", 20, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const { newPassword } = parseBody(adminPasswordResetSchema, req.body);
        await res.locals.adminService.resetUserPassword(
          requireUid(req),
          req.params.userId,
          newPassword,
        );
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.delete(
    "/users/:userId",
    rateLimit("admin-delete-user", 20, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.adminService.deleteUser(requireUid(req), req.params.userId);
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/users/:userId/approval",
    rateLimit("admin-approval", 30, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { approvalStatus, gradeSection } = parseBody(userApprovalSchema, req.body);
        await res.locals.adminService.setUserStatus(
          requireUid(req),
          req.params.userId,
          approvalStatus,
          gradeSection,
        );
        res.status(200).json({ userId: req.params.userId, status: approvalStatus });
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/users/:userId/reject",
    rateLimit("admin-reject-registration", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        await res.locals.adminService.rejectPendingUser(
          requireUid(req),
          req.params.userId,
        );
        res.status(204).end();
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent-student-links",
    rateLimit("admin-list-links", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.adminService.listParentStudentLinks(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/parent-student-links",
    rateLimit("admin-create-link", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(parentStudentLinkSchema, req.body);
        res.status(201).json(
          await res.locals.adminService.createParentStudentLink(
            requireUid(req),
            input.parentUserId,
            input.studentUserId,
          ),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/parent-student-links/:linkId/approval",
    rateLimit("admin-link-approval", 30, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { approvalStatus } = parseBody(approvalSchema, req.body);
        const status = await res.locals.adminService.setLinkStatus(
          requireUid(req),
          req.params.linkId,
          approvalStatus,
        );
        res.status(200).json({ linkId: req.params.linkId, status });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/scores",
    rateLimit("admin-list-scores", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const studentUserId = typeof req.query.studentUserId === "string"
          ? req.query.studentUserId
          : undefined;
        res.status(200).json(
          await res.locals.adminService.listScores(requireUid(req), studentUserId),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/scores/import",
    rateLimit("admin-import-scores", 20, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { scores } = parseBody(studentScoresImportSchema, req.body);
        res.status(201).json(
          await res.locals.adminService.recordScores(requireUid(req), scores),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/scores",
    rateLimit("admin-record-score", 60, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const input = parseBody(studentScoreSchema, req.body);
        res.status(201).json(await res.locals.adminService.recordScore(requireUid(req), input));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/settings",
    rateLimit("admin-get-settings", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(await res.locals.adminService.getSettings(requireUid(req)));
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/settings",
    rateLimit("admin-update-settings", 30, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const settings = parseBody(platformSettingsSchema, req.body);
        res.status(200).json(
          await res.locals.adminService.updateSettings(requireUid(req), settings),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/database",
    rateLimit("admin-database", 120, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(200).json(
          await res.locals.adminService.getDatabaseStatus(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/database/seed",
    rateLimit("admin-database-seed", 10, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const inserted = await res.locals.adminService.seedScores(requireUid(req));
        res.status(200).json({ inserted });
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/database/backup",
    rateLimit("admin-database-backup", 5, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        res.status(201).json(
          await res.locals.adminService.createBackup(requireUid(req)),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/database/reset",
    rateLimit("admin-database-reset", 3, HOUR),
    requireIdentity,
    async (req, res, next) => {
      try {
        const { confirmation } = parseBody(resetConfirmationSchema, req.body);
        const deleted = await res.locals.adminService.resetDemoData(
          requireUid(req),
          confirmation,
        );
        res.status(200).json({ deleted });
      } catch (error) {
        next(error);
      }
    },
  );

  return router;
}

function requireUid(req: Request): string {
  if (!req.firebaseUid) {
    throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
  }
  return req.firebaseUid;
}

function parseRegionalResultsCsv(csv: string) {
    const rows: string[][] = [];
    let row: string[] = [];
    let cell = "";
    let quoted = false;
    for (let index = 0; index < csv.length; index += 1) {
      const character = csv[index];
      if (quoted) {
        if (character === '"' && csv[index + 1] === '"') {
          cell += '"';
          index += 1;
        } else if (character === '"') {
          quoted = false;
        } else {
          cell += character;
        }
      } else if (character === '"' && cell.length === 0) {
        quoted = true;
      } else if (character === ",") {
        row.push(cell);
        cell = "";
      } else if (character === "\n" || character === "\r") {
        if (character === "\r" && csv[index + 1] === "\n") index += 1;
        row.push(cell);
        if (row.some((value) => value.trim())) rows.push(row);
        row = [];
        cell = "";
      } else {
        cell += character;
      }
    }
    if (quoted) throw new HttpError(400, "VALIDATION_ERROR", "CSV contains an unterminated quoted field.");
    row.push(cell);
    if (row.some((value) => value.trim())) rows.push(row);
    if (rows.length < 2) throw new HttpError(400, "VALIDATION_ERROR", "CSV must include a header and at least one result.");

    const headers = rows[0].map((header, index) =>
      (index === 0 ? header.replace(/^\uFEFF/, "") : header).trim().toLowerCase(),
    );
    const required = ["subject", "score"];
    if (!required.every((header) => headers.includes(header)) ||
        (!headers.includes("total_questions") && !headers.includes("total")) ||
        (!headers.includes("exam_year") && !headers.includes("year")) ||
        (!headers.includes("student_username") && !headers.includes("username") &&
          !headers.includes("roll_no"))) {
      throw new HttpError(400, "VALIDATION_ERROR", "CSV requires student_username or roll_no, exam_year, subject, score, and total or total_questions columns.");
    }
    return rows.slice(1).map((cells) => {
      const values = Object.fromEntries(headers.map((header, index) => [header, cells[index] ?? ""]));
      const score = String(values.score ?? "").trim();
      const total = String(values.total_questions ?? values.total ?? "").trim();
      if (!/^\d+$/.test(score) || !/^\d+$/.test(total)) {
        throw new HttpError(400, "VALIDATION_ERROR", "CSV score and total_questions values must be whole numbers.");
      }
      return {
        student_username: String(values.student_username ?? values.username ?? "").trim() || undefined,
        roll_no: String(values.roll_no ?? "").trim() || undefined,
        exam_year: String(values.exam_year ?? values.year ?? "").trim(),
        subject: String(values.subject ?? "").trim(),
        score: Number(score),
        total_questions: Number(total),
      };
    });
}
