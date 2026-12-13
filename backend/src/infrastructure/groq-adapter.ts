import { AppConfig } from "./config";
import { HttpError } from "../domain/errors";
import { ExplanationGenerator } from "../application/learning-service";

export function explanationReadiness(config: AppConfig): { ready: boolean } {
  return { ready: Boolean(config.groqApiKey) };
}

export class GroqExplanationAdapter implements ExplanationGenerator {
  constructor(
    private readonly apiKey: string,
    readonly modelUsed = "llama-3.3-70b-versatile",
    private readonly request: typeof fetch = fetch,
  ) {}

  async explain(input: Parameters<ExplanationGenerator["explain"]>[0]): Promise<string> {
    let response: Response;
    try {
      response = await this.request("https://api.groq.com/openai/v1/chat/completions", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${this.apiKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          model: this.modelUsed,
          temperature: 0.2,
          max_tokens: 700,
          messages: [
            {
                role: "system",
                content: [
                  "You are a patient tutor for Grade 8 students at MAU Community School.",
                  "Give a concise, student-friendly step-by-step explanation of the correct answer, why the student's answer is right or wrong, and a simple example.",
                  "Do not reveal hidden reasoning. Do not generate new quiz questions.",
                  input.language === "am"
                    ? "Respond in natural Ethiopian Amharic using the Ethiopic script. Explain the Grade 8 concept clearly in language familiar to Ethiopian students."
                    : "Respond in clear English.",
                ].join(" "),
            },
            {
              role: "user",
              content: JSON.stringify({
                grade: input.grade,
                subject: input.subject,
                chapter: input.chapter,
                question: input.question,
                options: input.options,
                correctAnswer: input.correctAnswer,
                studentAnswer: input.studentAnswer,
              }),
            },
          ],
        }),
        signal: AbortSignal.timeout(15000),
      });
    } catch (error) {
      console.error("Groq explanation request failed", {
        cause: error instanceof Error ? error.name : "unknown",
      });
      throw new HttpError(503, "EXPLANATION_UNAVAILABLE", "Check Internet Connection");
    }

    if (!response.ok) {
      console.error("Groq explanation request was rejected", { status: response.status });
      throw new HttpError(503, "EXPLANATION_UNAVAILABLE", "Check Internet Connection");
    }

    let body: unknown;
    try {
      body = await response.json();
    } catch {
      throw new HttpError(
        503,
        "EXPLANATION_INVALID",
        "Check Internet Connection",
      );
    }
    const explanation = this.readContent(body);
    if (!explanation) {
      throw new HttpError(503, "EXPLANATION_INVALID", "The AI explanation could not be read.");
    }
    return explanation;
  }

  private readContent(body: unknown): string | null {
    if (!body || typeof body !== "object") return null;
    const choices = (body as { choices?: unknown }).choices;
    if (!Array.isArray(choices) || !choices[0] || typeof choices[0] !== "object") return null;
    const message = (choices[0] as { message?: unknown }).message;
    if (!message || typeof message !== "object") return null;
    const content = (message as { content?: unknown }).content;
    if (typeof content !== "string") return null;
    const clean = content.trim();
    return clean.length > 0 && clean.length <= 6000 ? clean : null;
  }
}
