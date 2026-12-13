import assert from "node:assert/strict";
import express, { RequestHandler } from "express";
import { test } from "node:test";
import { createLearningRouter } from "../src/application/http/learning-routes";

test("student subject content and catalog aliases register at router setup", async () => {
  const app = express();
  const learningService = {
    listStudentBooks: async () => [],
    listQuizzes: async (_uid: string, filter: { examType: string }) =>
      filter.examType === "PAST_EXAM"
        ? [{
            id: "exam-2018",
            subject: "Mathematics",
            chapter: "Chapter 1",
            examYear: "2018 E.C.",
          }]
        : [],
    listVideos: async () => [{
      id: "video-1",
      subject: "Mathematics",
      chapter: "Chapter 1",
    }],
    getStudentSubjectCatalog: async () => [{
      subject: "Mathematics",
      grade: 8,
    }],
  };
  const identity: RequestHandler = (req, _res, next) => {
    req.firebaseUid = "student-uid";
    next();
  };

  app.use((_req, res, next) => {
    res.locals.learningService = learningService;
    next();
  });
  app.use(
    "/api",
    createLearningRouter(
      () => (_req, _res, next) => next(),
      identity,
    ),
  );

  const server = app.listen(0);
  await new Promise<void>((resolve) => server.once("listening", resolve));
  try {
    const address = server.address();
    assert.ok(address && typeof address === "object");
    const baseUrl = `http://127.0.0.1:${address.port}/api`;

    const contentResponse = await fetch(
      `${baseUrl}/student/subjects/grade-8-mathematics/content?type=past_exam&year=2018%20E.C.`,
    );
    assert.equal(contentResponse.status, 200);
    const content = await contentResponse.json() as {
      past_exams: Array<{ id: string }>;
      chapters: { pastExams: Record<string, Array<{ id: string }>> };
      videos: Array<{ id: string }>;
    };
    assert.deepEqual(content.past_exams.map((exam) => exam.id), ["exam-2018"]);
    assert.deepEqual(
      content.chapters.pastExams["Chapter 1"].map((exam) => exam.id),
      ["exam-2018"],
    );
    assert.deepEqual(content.videos.map((video) => video.id), ["video-1"]);

    const catalogResponse = await fetch(`${baseUrl}/student/subjects`);
    assert.equal(catalogResponse.status, 200);
    assert.deepEqual(await catalogResponse.json(), [{
      subject: "Mathematics",
      grade: 8,
    }]);
  } finally {
    await new Promise<void>((resolve, reject) => {
      server.close((error) => error ? reject(error) : resolve());
    });
  }
});
