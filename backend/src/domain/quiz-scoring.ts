import { QuizQuestion, QuizResultAnswer } from "./learning-models";

export interface QuizScore {
  score: number;
  totalQuestions: number;
  percentage: number;
  masteryLevel: "Excellent" | "Good" | "At-Risk";
}

export function scoreLearningQuiz(
  questions: QuizQuestion[],
  answers: QuizResultAnswer[],
): QuizScore {
  const answerByQuestion = new Map(
    answers.map((answer) => [answer.questionId, answer.answer]),
  );
  const score = questions.filter(
    (question) =>
      question.correctAnswer !== null &&
      answerByQuestion.get(question.id) ===
      question.correctAnswer,
  ).length;
  const totalQuestions = questions.length;
  const percentage = totalQuestions === 0
    ? 0
    : Math.round((100 * score / totalQuestions) * 100) / 100;
  return {
    score,
    totalQuestions,
    percentage,
    masteryLevel:
      percentage < 50 ? "At-Risk" : percentage >= 80 ? "Excellent" : "Good",
  };
}
