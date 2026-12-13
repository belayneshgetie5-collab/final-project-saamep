import { app } from "./index";

const port = 3000;

if (!process.env.GROQ_API_KEY?.trim()) {
  console.warn(
    "GROQ_API_KEY is empty; Explain This will be unavailable until configured in backend/.env.",
  );
}

app.listen(port, "0.0.0.0", () => {
  console.info(`SAAMEP API listening on http://localhost:${port}`);
});
