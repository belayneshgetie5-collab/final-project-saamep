-- Run as the Supabase project owner. The API uses the service role; do not
-- apply this migration automatically to a live database.

ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS preferred_language text NOT NULL DEFAULT 'en';
ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_preferred_language_check;
ALTER TABLE public.users
  ADD CONSTRAINT users_preferred_language_check
    CHECK (preferred_language IN ('en', 'am')) NOT VALID;

ALTER TABLE public.learning_materials
    ADD COLUMN IF NOT EXISTS title_am text,
    ADD COLUMN IF NOT EXISTS description_am text,
    ADD COLUMN IF NOT EXISTS chapter_am text;

ALTER TABLE public.videos
    ADD COLUMN IF NOT EXISTS title_am text,
    ADD COLUMN IF NOT EXISTS description_am text,
    ADD COLUMN IF NOT EXISTS chapter_am text;

ALTER TABLE public.quizzes
    ADD COLUMN IF NOT EXISTS title_am text,
    ADD COLUMN IF NOT EXISTS chapter_am text;

ALTER TABLE public.questions
    ADD COLUMN IF NOT EXISTS question_text_am text,
    ADD COLUMN IF NOT EXISTS options_am jsonb;
ALTER TABLE public.questions
    DROP CONSTRAINT IF EXISTS questions_options_am_check;
ALTER TABLE public.questions
    ADD CONSTRAINT questions_options_am_check
      CHECK (options_am IS NULL OR jsonb_typeof(options_am) = 'array') NOT VALID;

ALTER TABLE public.learning_questions
    ADD COLUMN IF NOT EXISTS chapter_am text,
    ADD COLUMN IF NOT EXISTS prompt_am text,
    ADD COLUMN IF NOT EXISTS options_am jsonb;
ALTER TABLE public.learning_questions
    DROP CONSTRAINT IF EXISTS learning_questions_options_am_check;
ALTER TABLE public.learning_questions
    ADD CONSTRAINT learning_questions_options_am_check
      CHECK (options_am IS NULL OR jsonb_typeof(options_am) = 'array') NOT VALID;

ALTER TABLE public.ai_explanations
  ADD COLUMN IF NOT EXISTS language text;
UPDATE public.ai_explanations SET language = 'en' WHERE language IS NULL;
ALTER TABLE public.ai_explanations
  ALTER COLUMN language SET DEFAULT 'en',
  ALTER COLUMN language SET NOT NULL,
  DROP CONSTRAINT IF EXISTS ai_explanations_language_check;
ALTER TABLE public.ai_explanations
  ADD CONSTRAINT ai_explanations_language_check
    CHECK (language IN ('en', 'am')) NOT VALID;
DROP INDEX IF EXISTS public.idx_ai_explanations_question_choice;
CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_explanations_question_choice_language
  ON public.ai_explanations(question_id, student_choice, language);

ALTER TABLE public.question_explanations
  ADD COLUMN IF NOT EXISTS language text;
UPDATE public.question_explanations SET language = 'en' WHERE language IS NULL;
ALTER TABLE public.question_explanations
  ALTER COLUMN language SET DEFAULT 'en',
  ALTER COLUMN language SET NOT NULL,
  DROP CONSTRAINT IF EXISTS question_explanations_language_check,
  DROP CONSTRAINT IF EXISTS question_explanations_pkey;
ALTER TABLE public.question_explanations
  ADD CONSTRAINT question_explanations_language_check
    CHECK (language IN ('en', 'am')) NOT VALID;
CREATE UNIQUE INDEX IF NOT EXISTS idx_question_explanations_question_language
  ON public.question_explanations(question_id, language);

ALTER TABLE public.study_plans
  ADD COLUMN IF NOT EXISTS title text,
  ADD COLUMN IF NOT EXISTS title_am text,
  ADD COLUMN IF NOT EXISTS weak_topic_am text,
  ADD COLUMN IF NOT EXISTS teacher_note_am text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS days_am jsonb NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.study_plans
  DROP CONSTRAINT IF EXISTS study_plans_days_am_check;
ALTER TABLE public.study_plans
  ADD CONSTRAINT study_plans_days_am_check
    CHECK (jsonb_typeof(days_am) = 'array') NOT VALID;
