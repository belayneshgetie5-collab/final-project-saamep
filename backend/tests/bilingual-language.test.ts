import assert from "node:assert/strict";
import { test } from "node:test";
import { AdminService } from "../src/application/admin-service";
import { AuthService } from "../src/application/auth-service";
import { AuthRepository, AdminRepository } from "../src/application/ports";
import {
  localizeLearningContent,
  localizeMessage,
  localizeStudyPlan,
  selectLanguage,
} from "../src/domain/language";
import { UserProfile } from "../src/domain/models";

test("language selection prefers query, then Accept-Language, then persisted preference, then English", () => {
  assert.equal(selectLanguage("am-ET", "en-US,en;q=0.9", "en"), "am");
  assert.equal(selectLanguage(undefined, "en-US;q=0.4, am;q=0.9", "en"), "am");
  assert.equal(selectLanguage(undefined, undefined, "am"), "am");
  assert.equal(selectLanguage(undefined, undefined), "en");
});

test("Amharic error localization uses a translated fallback without changing the error code", () => {
  const code = "UNMAPPED_ERROR_CODE";
  const response = {
    code,
    message: localizeMessage(code, "An English-only message.", "am"),
  };
  assert.notEqual(response.message, "An English-only message.");
  assert.match(response.message, /[\u1200-\u137f]/);
  assert.equal(response.code, code);
});

test("pending approval message localizes from English to Amharic without changing its code", () => {
  const code = "pending_approval";
  const english = localizeMessage(
    code,
    "Account Pending Admin Approval.",
    "en",
  );
  const amharic = localizeMessage(
    code,
    "Account Pending Admin Approval.",
    "am",
  );

  assert.equal(english, "Account Pending Admin Approval.");
  assert.equal(
    amharic,
    "መለያዎ የአስተዳዳሪ ማጽደቂያን በመጠበቅ ላይ ነው።",
  );
  assert.notEqual(english, amharic);
});

test("Parent access errors and assessment titles localize to Amharic", () => {
  const amharicError = localizeMessage(
    "PARENT_STUDENT_LINK_REQUIRED",
    "A parent can only view progress for an actively linked student.",
    "am",
  );
  assert.match(amharicError, /[\u1200-\u137f]/);
  assert.doesNotMatch(amharicError, /parent|student|progress/i);

  const assessment = localizeLearningContent({
    assessment: "Chapter 1 Knowledge Check",
    assessmentAm: "የምዕራፍ 1 የእውቀት ማረጋገጫ",
  }, "am");
  assert.equal(assessment.assessment, "የምዕራፍ 1 የእውቀት ማረጋገጫ");
});

test("authenticated language update persists preference and returns it in the profile", async () => {
  let storedLanguage = "en";
  const profile: UserProfile = {
    id: "student-id",
    firebase_uid: "student-uid",
    role: "Student",
    full_name: "Student",
    username: "student",
    email: "student@example.test",
    school: "MAU Community School",
    status: "Active",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
    preferred_language: "en",
  };
  const repository = {
    findByFirebaseUid: async () => ({ ...profile, preferred_language: storedLanguage }),
    updatePreferredLanguage: async (_id: string, language: "en" | "am") => {
      storedLanguage = language;
      return { ...profile, preferred_language: language };
    },
  } as unknown as AuthRepository;
  const service = new AuthService(
    repository,
    {} as never,
    {} as never,
    {} as never,
    "unused-test-key",
    "MAU Community School",
  );

  const response = await service.updatePreferredLanguage("student-uid", "am");
  assert.equal(storedLanguage, "am");
  assert.equal(response.preferredLanguage, "am");
});

test("student export includes a UTF-8 BOM and localized Amharic headers", async () => {
  const admin: UserProfile = {
    id: "admin-id",
    firebase_uid: "admin-uid",
    role: "Admin",
    full_name: "Admin",
    username: "admin",
    email: "admin@example.test",
    school: "MAU Community School",
    status: "Active",
    security_question: "",
    security_answer_hash: "",
    created_at: "",
    updated_at: "",
  };
  const repository = {
    findByFirebaseUid: async () => admin,
  } as unknown as AuthRepository;
  const adminRepository = {
    listUsers: async () => [],
    getScores: async () => [],
  } as unknown as AdminRepository;
  const service = new AdminService(
    repository,
    adminRepository,
    {} as never,
    {} as never,
    {} as never,
    "MAU Community School",
  );

  const csv = await service.exportStudentsCsv("admin-uid", {}, "am");
  assert.equal(csv.charCodeAt(0), 0xfeff);
  assert.match(csv, /የተጠቃሚ ስም/);
});

test("Amharic study-plan text replaces English fields when localized data exists", () => {
  const plan = {
    weakTopic: "Fractions",
    weakTopicAmharic: "ክፍልፋዮች",
    guidance: "Review examples.",
    guidanceAmharic: "ምሳሌዎችን ይከልሱ።",
    days: [{ day: 1, chapter: "Fractions", focus: "Practice", tasks: ["Review"], completed: false }],
    daysAmharic: [{ day: 1, chapter: "ክፍልፋዮች", focus: "ልምምድ", tasks: ["ክለሳ"], completed: false }],
  };
  const localized = localizeStudyPlan(plan, "am");
  assert.equal(localized.weakTopic, "ክፍልፋዮች");
  assert.equal(localized.guidance, "ምሳሌዎችን ይከልሱ።");
  assert.equal(localized.days[0].focus, "ልምምድ");
});

test("Amharic content localization translates nested assessment and material fields", () => {
  const content = {
    title: "Fractions",
    titleAm: "ክፍልፋዮች",
    chapters: [{
      chapter: "Unit 1",
      chapterAm: "ምዕራፍ 1",
      questions: [{
        questionText: "Choose an equivalent fraction.",
        questionTextAm: "ተመሳሳይ ክፍልፋይ ይምረጡ።",
        options: ["A", "B"],
        optionsAm: ["አ", "በ"],
      }],
    }],
  };
  const localized = localizeLearningContent(content, "am");
  assert.equal(localized.title, "ክፍልፋዮች");
  assert.equal(localized.chapters[0].chapter, "ምዕራፍ 1");
  assert.equal(localized.chapters[0].questions[0].questionText, "ተመሳሳይ ክፍልፋይ ይምረጡ።");
  assert.deepEqual(localized.chapters[0].questions[0].options, ["አ", "በ"]);
});
