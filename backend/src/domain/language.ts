export const SUPPORTED_LANGUAGES = ["en", "am"] as const;
export type Language = (typeof SUPPORTED_LANGUAGES)[number];

export function parseLanguage(value: unknown): Language | undefined {
  if (typeof value !== "string") return undefined;
  const normalized = value.trim().toLowerCase().split(/[-_]/, 1)[0];
  return normalized === "en" || normalized === "am" ? normalized : undefined;
}

export function selectLanguage(
  requested: unknown,
  acceptLanguage: string | undefined,
  persisted?: unknown,
): Language {
  const explicit = parseLanguage(requested);
  if (explicit) return explicit;

  const header = acceptLanguage
    ?.split(",")
    .map((item, index) => {
      const [tag, ...parameters] = item.trim().split(";");
      const quality = parameters
        .map((parameter) => parameter.trim().match(/^q=(0(?:\.\d+)?|1(?:\.0+)?)$/i)?.[1])
        .find((value) => value !== undefined);
      return {
        language: parseLanguage(tag),
        quality: quality === undefined ? 1 : Number(quality),
        index,
      };
    })
    .filter((item) => item.language && item.quality > 0)
    .sort((left, right) => right.quality - left.quality || left.index - right.index)
    .find((item) => item.language)?.language;

  return header ?? parseLanguage(persisted) ?? "en";
}

const AMHARIC_MESSAGES: Record<string, string> = {
  pending_approval: "መለያዎ የአስተዳዳሪ ማጽደቂያን በመጠበቅ ላይ ነው።",
  account_suspended: "መለያዎ ታግዷል። እባክዎ የትምህርት ቤቱን አስተዳዳሪ ያነጋግሩ።",
  INVALID_CREDENTIALS: "የተሳሳተ የተጠቃሚ ስም ወይም የይለፍ ቃል።",
  PARENTS_VIEW_ONLY: "ወላጆች ውጤት የማየት መብት ብቻ አላቸው።",
  FORBIDDEN: "ይህን እርምጃ ለማድረግ ፈቃድ የለዎትም።",
  PARENT_STUDENT_LINK_REQUIRED: "ወላጆች ከተገናኙና ከጸደቁ ተማሪዎች መረጃ ብቻ ማየት ይችላሉ።",
  LINKED_STUDENT_NOT_FOUND: "የተገናኘው ተማሪ አልተገኘም።",
  LINK_STUDENT_UNRESOLVED: "ከማጽደቅዎ በፊት የተማሪው ስም ንቁ የ8ኛ ክፍል ተማሪን መጠቆም አለበት።",
  STUDENT_USERNAME_NOT_FOUND: "የተማሪው የተጠቃሚ ስም አልተገኘም።",
  ACCESS_DENIED: "ይህን መረጃ ለማግኘት ንቁ መለያ ያስፈልጋል።",
  AUTHENTICATION_REQUIRED: "የFirebase መታወቂያ ቶከን ያስፈልጋል።",
  INVALID_TOKEN: "የFirebase መታወቂያ ቶከኑ ትክክል አይደለም ወይም ጊዜው አልፎበታል።",
  VALIDATION_ERROR: "የጥያቄው መረጃ ትክክል አይደለም።",
  NOT_FOUND: "የተጠየቀው አድራሻ አልተገኘም።",
  ORIGIN_NOT_ALLOWED: "ይህ ምንጭ አልተፈቀደም።",
  AI_UNAVAILABLE: "የማብራሪያ አገልግሎቱ አሁን አይገኝም።",
  EXPLANATION_UNAVAILABLE: "ማብራሪያውን ማግኘት አልተቻለም።",
  EXPLANATION_INVALID: "የAI ማብራሪያው ሊነበብ አልቻለም።",
  QUIZ_REVIEW_NOT_FOUND: "ይህ ጥያቄ በፈተናው ውጤት ውስጥ አልተገኘም።",
  STUDENT_CHOICE_MISMATCH: "የተመረጠው መልስ ከፈተናው ውጤት ጋር አይዛመድም።",
  PROFILE_NOT_FOUND: "ከዚህ መለያ ጋር የተያያዘ መገለጫ አልተገኘም።",
  PREFERRED_LANGUAGE_INVALID: "ቋንቋው እንግሊዝኛ (en) ወይም አማርኛ (am) መሆን አለበት።",
  PREFERRED_LANGUAGE_UPDATED: "የመለያዎ ቋንቋ ተቀይሯል።",
  PASSWORD_UPDATED: "የማለፊያ ቃሉ ተቀይሯል። ለመቀጠል እንደገና ይግቡ።",
  MATERIAL_DELETED: "ፋይሉ በተሳካ ሁኔታ ተሰርዟል።",
  INVALID_FILE_NAME: "የቁሳቁሱ ፋይል ስም ትክክል አይደለም።",
  REGIONAL_RESULT_SEALED: "የክልል ፈተና ውጤትዎ ተመዝግቧል፤ እስኪለቀቅ ድረስ ይጠብቁ።",
  REGIONAL_RESULTS_PUBLISHED: "የክልል ፈተና ውጤቶች ታትመዋል።",
  REGIONAL_RESULTS_UPLOADED: "የክልል ፈተና ውጤቶች ተጭነው ታትመዋል።",
};

export function localizeMessage(
  code: string,
  fallback: string,
  language: Language,
): string {
  return language === "am"
    ? AMHARIC_MESSAGES[code] ?? "የተጠየቀውን ሂደት ማጠናቀቅ አልተቻለም።"
    : fallback;
}

const localizedFields: Record<string, string> = {
  title: "titleAm",
  description: "descriptionAm",
  content: "descriptionAm",
  chapter: "chapterAm",
  assessment: "assessmentAm",
  questionText: "questionTextAm",
  options: "optionsAm",
  prompt: "promptAm",
  weakTopic: "weakTopicAmharic",
  guidance: "guidanceAmharic",
  days: "daysAmharic",
};

export function localizeLearningContent<T>(value: T, language: Language): T {
  if (language !== "am" || value == null) return value;
  if (Array.isArray(value)) {
    return value.map((item) => localizeLearningContent(item, language)) as T;
  }
  if (typeof value !== "object") return value;

  const record = value as Record<string, unknown>;
  const localized: Record<string, unknown> = {};
  for (const [key, child] of Object.entries(record)) {
    const translationKey = localizedFields[key];
    const translation = translationKey ? record[translationKey] : undefined;
    localized[key] = translation ?? child;
  }
  for (const key of Object.keys(localized)) {
    localized[key] = localizeLearningContent(localized[key], language);
  }
  return localized as T;
}

export function localizedCsvHeaders(language: Language): string[] {
  return language === "am"
    ? ["የተጠቃሚ ስም", "ሙሉ ስም", "ኢሜይል", "ክፍል", "ጾታ", "ሁኔታ", "አማካይ የፈተና ውጤት (%)", "የፈተና ብዛት"]
    : ["Username", "Full name", "Email", "Section", "Gender", "Status", "Average quiz score (%)", "Quiz attempts"];
}

export function localizeStudyPlan<T extends {
  weakTopic: string;
  guidance?: string;
  days: Array<{ day: number; chapter: string; focus: string; tasks: string[]; completed: boolean }>;
  weakTopicAmharic?: string;
  guidanceAmharic?: string;
  daysAmharic?: Array<{ day: number; chapter: string; focus: string; tasks: string[]; completed: boolean }>;
}>(plan: T, language: Language): T {
  if (language !== "am") return plan;
  return {
    ...plan,
    weakTopic: plan.weakTopicAmharic?.trim() ? plan.weakTopicAmharic : plan.weakTopic,
    guidance: plan.guidanceAmharic?.trim() ? plan.guidanceAmharic : plan.guidance,
    days: plan.daysAmharic?.length ? plan.daysAmharic : plan.days,
  };
}

export function localizeStudyPlans<T extends Parameters<typeof localizeStudyPlan>[0]>(
  plans: T[],
  language: Language,
): T[] {
  return plans.map((plan) => localizeStudyPlan(plan, language));
}
