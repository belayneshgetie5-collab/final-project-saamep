export class HttpError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = "HttpError";
  }
}

export function asHttpError(error: unknown): HttpError {
  if (error instanceof HttpError) return error;
  const providerError = error as { status?: number; type?: string } | null;
  if (providerError?.status === 400 && providerError.type === "entity.parse.failed") {
    return new HttpError(400, "INVALID_JSON", "Request body must be valid JSON.");
  }
  if (providerError?.status === 413 && providerError.type === "entity.too.large") {
    return new HttpError(413, "PAYLOAD_TOO_LARGE", "Request body exceeds the allowed size.");
  }
  return new HttpError(500, "INTERNAL_ERROR", "An unexpected error occurred.");
}
