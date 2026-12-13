import "dotenv/config";
import express, { ErrorRequestHandler, Request, Response, NextFunction } from "express";
import helmet from "helmet";
import path from "node:path";
import { onRequest } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineSecret } from "firebase-functions/params";
import { loadConfig } from "./infrastructure/config";
import { HttpError, asHttpError } from "./domain/errors";
import { localizeMessage, selectLanguage } from "./domain/language";
import { createAuthRouter } from "./application/http/auth-routes";
import { createAdminRouter } from "./application/http/admin-routes";
import { createLearningRouter } from "./application/http/learning-routes";
import { AuthService } from "./application/auth-service";
import { AdminService } from "./application/admin-service";
import { LearningService } from "./application/learning-service";
import { SupabaseAdminRepository } from "./infrastructure/supabase-admin";
import { SupabaseLearningRepository } from "./infrastructure/supabase-learning";
import { GroqExplanationAdapter } from "./infrastructure/groq-adapter";
import { firebaseAuth, firestore, FirebaseIdentityProvider, FirestoreProfileMirror } from "./infrastructure/firebase";
import { getSupabase, SupabaseAuthRepository } from "./infrastructure/supabase";
import { BcryptPasswordHasher } from "./infrastructure/passwords";
import { rateLimit } from "./infrastructure/rate-limit";
import { createRequireIdentity } from "./application/http/auth-middleware";

const supabaseServiceRoleKey = defineSecret("SUPABASE_SERVICE_ROLE_KEY");
const groqApiKey = defineSecret("GROQ_API_KEY");
let groqApiKeyResolutionAttempted = false;
let groqMissingKeyNoticeLogged = false;
export const app = express();
const requireIdentity = createRequireIdentity(
  async (token) => {
    const decoded = await firebaseAuth.verifyIdToken(token, true);
    return { uid: decoded.uid };
  },
  async (uid, res) => {
    res.locals.preferredLanguage = await res.locals.authService.assertActiveAccount(uid);
  },
);

app.disable("x-powered-by");
app.use(helmet());
app.use((req: Request, res: Response, next: NextFunction) => {
  try {
    const settings = loadConfig({
      ...process.env,
      SUPABASE_SERVICE_ROLE_KEY:
        process.env.SUPABASE_SERVICE_ROLE_KEY ?? supabaseServiceRoleKey.value(),
    });
    res.locals.config = settings;

    const origin = req.header("origin");
    if (origin && !isAllowedOrigin(origin, settings.corsOrigins)) {
      next(new HttpError(403, "ORIGIN_NOT_ALLOWED", "This origin is not allowed."));
      return;
    }
    if (origin) {
      res.setHeader("Access-Control-Allow-Origin", origin);
      res.setHeader("Vary", "Origin");
    }
    res.setHeader(
      "Access-Control-Allow-Headers",
      "Authorization, Content-Type, Content-Disposition, Idempotency-Key",
    );
    res.setHeader("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS");
    res.setHeader("Access-Control-Expose-Headers", "Content-Disposition");
    res.setHeader("Cache-Control", "no-store");
    if (req.method === "OPTIONS") {
      res.status(204).end();
      return;
    }
    const supabase = getSupabase(settings);
    const repository = new SupabaseAuthRepository(supabase);
    const adminRepository = new SupabaseAdminRepository(
      supabase,
      new URL(settings.supabaseUrl).host,
    );
    const learningRepository = new SupabaseLearningRepository(
      supabase,
      settings.materialStorage,
    );
    const identity = new FirebaseIdentityProvider(firebaseAuth);
    const mirror = new FirestoreProfileMirror(firestore);
    const hasher = new BcryptPasswordHasher();
    res.locals.authService = new AuthService(
      repository,
      identity,
      mirror,
      hasher,
      settings.supabaseServiceRoleKey,
      settings.mauSchoolName,
      adminRepository,
    );
    res.locals.adminService = new AdminService(
      repository,
      adminRepository,
      identity,
      mirror,
      hasher,
      settings.mauSchoolName,
    );
    res.locals.learningService = new LearningService(
      repository,
      learningRepository,
      adminRepository,
      settings.groqApiKey?.trim()
        ? new GroqExplanationAdapter(settings.groqApiKey, settings.groqModel)
        : null,
    );
    next();
  } catch (error) {
    console.error("Backend configuration unavailable");
    next(error);
  }
});

app.use(express.text({ type: ["text/csv", "application/csv"], limit: "1mb" }));
app.use(express.json({ limit: "1mb", strict: true }));
app.use(express.urlencoded({ limit: "16kb", extended: false }));
app.get("/health", async (_req, res) => {
  try {
    const { error } = await getSupabase(res.locals.config)
      .from("users")
      .select("id")
      .limit(1)
      .abortSignal(AbortSignal.timeout(5000));
    if (error) {
      console.error("Database health check failed", { code: error.code });
      res.status(503).json({ status: "unavailable", database: "unavailable" });
      return;
    }
    res.status(200).json({ status: "ok", database: "connected" });
  } catch (error) {
    console.error("Database health check failed", {
      cause: error instanceof Error ? error.name : "unknown",
    });
    res.status(503).json({ status: "unavailable", database: "unavailable" });
  }
});
app.use(
  "/uploads/materials",
  express.static(path.resolve(process.cwd(), "uploads", "materials"), {
    dotfiles: "deny",
    index: false,
    setHeaders: (res, filePath) => {
      const extension = path.extname(filePath).toLowerCase();
      const contentType = {
        ".pdf": "application/pdf",
        ".doc": "application/msword",
        ".docx":
          "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      }[extension];
      if (contentType) res.setHeader("Content-Type", contentType);
      res.setHeader(
        "Content-Disposition",
        `inline; filename="${path.basename(filePath).replace(/["\\]/g, "_")}"`,
      );
    },
  }),
);
app.use("/auth", createAuthRouter(rateLimit, requireIdentity));
app.use("/api/auth", createAuthRouter(rateLimit, requireIdentity));
app.use("/admin", createAdminRouter(rateLimit, requireIdentity));
app.use("/api/admin", createAdminRouter(rateLimit, requireIdentity));
const learningRouter = createLearningRouter(rateLimit, requireIdentity);
app.use("/learning", learningRouter);
app.use("/student", learningRouter);
app.use("/", learningRouter);
app.use("/api", learningRouter);
app.use((req, res) => {
  const language = selectLanguage(req.query.lang, req.header("accept-language"), res.locals.preferredLanguage);
  const message = localizeMessage("NOT_FOUND", "Endpoint not found.", language);
  res.status(404).json({ error: { code: "NOT_FOUND", message } });
});

const errorHandler: ErrorRequestHandler = (error, req, res, _next) => {
  if (res.headersSent) return;
  let mapped = asHttpError(error);
  const language = selectLanguage(
    req.query.lang,
    req.header("accept-language"),
    res.locals.preferredLanguage,
  );
  const isMaterialFileUpload =
    (req.method === "POST" && /(?:^|\/)materials\/upload$/.test(req.path)) ||
    (req.method === "PUT" &&
      /(?:^|\/)materials\/[^/]+$/.test(req.path) &&
      req.is("multipart/form-data"));
  if (isMaterialFileUpload && !(error instanceof HttpError)) {
    const reason = error instanceof Error ? error.message : String(error);
    console.error("Material upload failed", { code: mapped.code, reason });
    mapped = new HttpError(500, "MATERIAL_UPLOAD_FAILED", `Material upload failed: ${reason}`);
  } else if (mapped.status >= 500) {
    const reason = error instanceof Error ? error.message : String(error);
    console.error("Request failed", { code: mapped.code, reason });
  }
  res.status(mapped.status).json({
    code: mapped.code,
    message: localizeMessage(mapped.code, mapped.message, language),
    error: { code: mapped.code, message: localizeMessage(mapped.code, mapped.message, language) },
  });
};
app.use(errorHandler);

function isAllowedOrigin(origin: string, configuredOrigins: string[]): boolean {
  if (configuredOrigins.includes(origin)) return true;
  if (process.env.NODE_ENV === "production") return false;
  try {
    const url = new URL(origin);
    return (
      url.protocol === "http:" &&
      url.origin === origin &&
      (url.hostname === "localhost" || url.hostname === "127.0.0.1")
    );
  } catch {
    return false;
  }
}

function handleApiRequest(req: Request, res: Response): void {
  if (!groqApiKeyResolutionAttempted) {
    groqApiKeyResolutionAttempted = true;
    if (!process.env.GROQ_API_KEY?.trim()) {
      try {
        const configuredKey = groqApiKey.value();
        if (configuredKey.trim()) process.env.GROQ_API_KEY = configuredKey;
      } catch {
        // An unset optional secret should leave Explain This unavailable, not the API.
      }
    }
  }
  if (!process.env.GROQ_API_KEY?.trim() && !groqMissingKeyNoticeLogged) {
    console.warn(
      "GROQ_API_KEY is empty; Explain This will be unavailable until configured in backend/.env or Firebase Secret Manager.",
    );
    groqMissingKeyNoticeLogged = true;
  }
  app(req, res);
}

export const api = onRequest(
  {
    region: "us-central1",
    timeoutSeconds: 300,
    memory: "1GiB",
    maxInstances: 20,
    concurrency: 40,
    secrets: [supabaseServiceRoleKey, groqApiKey],
  },
  handleApiRequest,
);

export const pruneAuthRateLimits = onSchedule(
  {
    schedule: "every day 03:15",
    timeZone: "Etc/UTC",
    region: "us-central1",
    secrets: [supabaseServiceRoleKey],
  },
  async () => {
    const settings = loadConfig({
      ...process.env,
      SUPABASE_SERVICE_ROLE_KEY: supabaseServiceRoleKey.value(),
    });
    const { data, error } = await getSupabase(settings).rpc("prune_auth_rate_limits");
    if (error) {
      console.error("Rate-limit cleanup failed", { code: error.code });
      throw new Error("Rate-limit cleanup failed");
    }
    console.info("Expired rate-limit rows pruned", { count: data });
  },
);
