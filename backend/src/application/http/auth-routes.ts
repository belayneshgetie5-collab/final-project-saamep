import { Router, Request, Response, NextFunction } from "express";
import { HttpError } from "../../domain/errors";
import {
  parseBody,
  parseIdempotencyKey,
  completeCredentialSetupSchema,
  loginAttemptSchema,
  recoverySchema,
  registerSchema,
  teacherProfileUpdateSchema,
  teacherSecurityQuestionSchema,
  parentProfileUpdateSchema,
  parentSecurityQuestionSchema,
  usernameQuerySchema,
  preferredLanguageSchema,
} from "../../domain/validation";
import { RequestHandler } from "express";
import { localizeMessage, selectLanguage } from "../../domain/language";

const HOUR = 60 * 60;

export function createAuthRouter(
  rateLimit: (action: string, limit: number, windowSeconds: number) => RequestHandler,
  requireIdentity: RequestHandler,
): Router {
  const router = Router();

  router.post(
    "/login/attempt",
    rateLimit("login", 10, HOUR),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { identifier } = parseBody(loginAttemptSchema, req.body);
        res.status(200).json({
          allowed: true,
          ...await res.locals.authService.resolveLoginIdentity(identifier),
        });
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/register",
    rateLimit("register", 5, HOUR),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const input = parseBody(registerSchema, req.body);
        const key = parseIdempotencyKey(req.header("Idempotency-Key"));
        const result = await res.locals.authService.register(input, key);
        res.setHeader("Idempotency-Replayed", result.replayed ? "true" : "false");
        res.status(201).json(result.receipt);
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/profile",
    rateLimit("profile", 120, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        res.status(200).json(await res.locals.authService.getActiveProfile(req.firebaseUid));
      } catch (error) {
        next(error);
      }
    },
  );

  router.patch(
    ["/profile/language", "/profile/preferred-language"],
    rateLimit("preferred-language-update", 30, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        const { preferredLanguage } = parseBody(preferredLanguageSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updatePreferredLanguage(req.firebaseUid, preferredLanguage),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    "/complete-credential-setup",
    rateLimit("complete-credential-setup", 10, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) {
          throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        }
        const input = parseBody(completeCredentialSetupSchema, req.body);
        await res.locals.authService.completeCredentialSetup(req.firebaseUid, input);
        res.status(200).json(await res.locals.authService.getActiveProfile(req.firebaseUid));
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/parent/profile",
    rateLimit("parent-profile-read", 120, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        res.status(200).json(
          await res.locals.authService.getParentProfile(req.firebaseUid),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/parent/profile",
    rateLimit("parent-profile-update", 30, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        const input = parseBody(parentProfileUpdateSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateParentProfile(req.firebaseUid, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/parent/security-question",
    rateLimit("parent-security-question-update", 10, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        const input = parseBody(parentSecurityQuestionSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateParentSecurityQuestion(req.firebaseUid, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/teacher/profile",
    rateLimit("teacher-profile-update", 30, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        const input = parseBody(teacherProfileUpdateSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateTeacherProfile(req.firebaseUid, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.put(
    "/teacher/security-question",
    rateLimit("teacher-security-question-update", 10, HOUR),
    requireIdentity,
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        if (!req.firebaseUid) throw new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired.");
        const input = parseBody(teacherSecurityQuestionSchema, req.body);
        res.status(200).json(
          await res.locals.authService.updateTeacherSecurityQuestion(req.firebaseUid, input),
        );
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/recovery-question",
    rateLimit("recovery-question", 10, HOUR),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const { username } = parseBody(usernameQuerySchema, req.query);
        res.status(200).json({ question: await res.locals.authService.getRecoveryQuestion(username) });
      } catch (error) {
        next(error);
      }
    },
  );

  router.post(
    ["/recover", "/forgot-password"],
    rateLimit("recover", 5, HOUR),
    async (req: Request, res: Response, next: NextFunction) => {
      try {
        const input = parseBody(recoverySchema, req.body);
        await res.locals.authService.recover(input.username, input.securityAnswer, input.newPassword);
        const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
        res.status(200).json({
          message: localizeMessage(
            "PASSWORD_UPDATED",
            "Password updated. Sign in again to continue.",
            language,
          ),
        });
      } catch (error) {
        next(error);
      }
    },
  );

  return router;
}
