import { z } from "zod";

const SCHOOL_NAME = "MAU Community School";
const configSchema = z.object({
  SUPABASE_URL: z.string().url(),
  SUPABASE_SERVICE_ROLE_KEY: z.string().min(1),
  MAU_SCHOOL_NAME: z.string().trim().default(SCHOOL_NAME).refine((value) => value === SCHOOL_NAME),
  CORS_ORIGINS: z.string().trim().min(1),
  GROQ_API_KEY: z.string().optional(),
  GROQ_MODEL: z.string().trim().min(1).optional(),
  MATERIAL_STORAGE: z.enum(["local", "supabase"]).default("supabase"),
});

export type AppConfig = {
  supabaseUrl: string;
  supabaseServiceRoleKey: string;
  mauSchoolName: typeof SCHOOL_NAME;
  corsOrigins: string[];
  groqApiKey?: string;
  groqModel: string;
  materialStorage: "local" | "supabase";
};

export function loadConfig(env: NodeJS.ProcessEnv = process.env): AppConfig {
  const parsed = configSchema.safeParse(env);
  if (!parsed.success) {
    const names = parsed.error.issues
      .map((issue) => issue.path.join("."))
      .filter(Boolean);
    throw new Error(`Invalid backend configuration: ${[...new Set(names)].join(", ")}`);
  }
  const corsOrigins = parsed.data.CORS_ORIGINS.split(",").map((origin) => origin.trim()).filter(Boolean);
  if (corsOrigins.length === 0 || corsOrigins.some((origin) => origin === "*")) {
    throw new Error("CORS_ORIGINS must contain explicit origins and cannot include '*'");
  }
  return {
    supabaseUrl: parsed.data.SUPABASE_URL,
    supabaseServiceRoleKey: parsed.data.SUPABASE_SERVICE_ROLE_KEY,
    mauSchoolName: SCHOOL_NAME,
    corsOrigins,
    groqApiKey: parsed.data.GROQ_API_KEY,
    groqModel: parsed.data.GROQ_MODEL ?? "llama-3.3-70b-versatile",
    materialStorage: parsed.data.MATERIAL_STORAGE,
  };
}
