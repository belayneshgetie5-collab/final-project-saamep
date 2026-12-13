import { createHmac } from "node:crypto";
import { Request, Response, NextFunction } from "express";
import { HttpError } from "../domain/errors";
import { AppConfig } from "./config";
import { getSupabase } from "./supabase";

export function rateLimit(action: string, limit: number, windowSeconds: number) {
  return async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const config = res.locals.config as AppConfig;
      const rawIp = req.ip || req.socket.remoteAddress || "unknown";
      const subjectHash = createHmac("sha256", config.supabaseServiceRoleKey).update(rawIp).digest("hex");
      const { data, error } = await getSupabase(config).rpc("consume_auth_rate_limit", {
        p_action: action,
        p_subject_hash: subjectHash,
        p_limit: limit,
        p_window_seconds: windowSeconds,
      });
      if (error) {
        console.error("Rate-limit service failed", { code: error.code });
        next(new HttpError(503, "RATE_LIMIT_UNAVAILABLE", "Request protection is temporarily unavailable."));
        return;
      }
      if (data !== true) {
        res.setHeader("Retry-After", String(windowSeconds));
        next(new HttpError(429, "RATE_LIMITED", "Too many requests. Try again later."));
        return;
      }
      next();
    } catch (error) {
      next(error);
    }
  };
}
