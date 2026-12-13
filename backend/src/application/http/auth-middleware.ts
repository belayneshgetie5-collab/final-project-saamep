import { Request, Response, NextFunction } from "express";
import { HttpError } from "../../domain/errors";

declare global {
  namespace Express {
    interface Request {
      firebaseUid?: string;
    }
  }
}

export function createRequireIdentity(
  verifyToken: (token: string) => Promise<{ uid: string }>,
  requireActiveProfile?: (uid: string, res: Response) => Promise<void>,
) {
  return async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    const match = (req.header("authorization") ?? "").match(/^Bearer\s+(.+)$/i);
    if (!match) {
      next(new HttpError(401, "AUTHENTICATION_REQUIRED", "A Firebase ID token is required."));
      return;
    }
    let uid: string;
    try {
      const decoded = await verifyToken(match[1]);
      uid = decoded.uid;
    } catch {
      next(new HttpError(401, "INVALID_TOKEN", "The Firebase ID token is invalid or expired."));
      return;
    }

    req.firebaseUid = uid;
    try {
      await requireActiveProfile?.(uid, res);
      next();
    } catch (error) {
      next(error);
    }
  };
}
