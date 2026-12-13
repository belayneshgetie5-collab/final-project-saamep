-- Learning content, quiz history, and study plans. Apply after the auth/admin migrations.
CREATE TABLE IF NOT EXISTS public.courses (
  course_id text PRIMARY KEY,
  grade text NOT NULL,
  course_name text NOT NULL UNIQUE
);
ALTER TABLE public.courses
  DROP CONSTRAINT IF EXISTS courses_course_name_key;
INSERT INTO public.courses(course_id, grade, course_name) VALUES
  ('Mathematics', 'Grade 8', 'Mathematics'),
  ('English', 'Grade 8', 'English'),
  ('General Science', 'Grade 8', 'General Science'),
  ('ሕብረተሰብ', 'Grade 8', 'ሕብረተሰብ'),
  ('Citizenship', 'Grade 8', 'Citizenship'),
  ('አማርኛ', 'Grade 8', 'አማርኛ')
ON CONFLICT (course_id) DO UPDATE
SET grade = EXCLUDED.grade, course_name = EXCLUDED.course_name;
CREATE UNIQUE INDEX IF NOT EXISTS idx_courses_name_grade
  ON public.courses(course_name, grade);

CREATE TABLE IF NOT EXISTS public.learning_materials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id uuid NOT NULL DEFAULT gen_random_uuid(),
  course_id text,
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 160),
  type text NOT NULL CHECK (type IN ('Textbook', 'Reference Book', 'PDF Notes', 'Past Exam', 'past_exam', 'YouTube Lesson')),
  subject text NOT NULL CHECK (length(btrim(subject)) BETWEEN 1 AND 120),
  grade text NOT NULL CHECK (length(btrim(grade)) BETWEEN 1 AND 40),
  chapter text NOT NULL CHECK (length(btrim(chapter)) BETWEEN 1 AND 120),
  exam_year text,
  content text,
  file_path text,
  file_name text,
  file_size bigint CHECK (file_size IS NULL OR file_size BETWEEN 0 AND 104857600),
  mime_type text,
  file_url text,
  book_category text CHECK (book_category IS NULL OR book_category IN ('textbook', 'recommendation', 'notes', 'past_exam')),
  source_type text CHECK (source_type IS NULL OR source_type IN ('upload', 'link')),
  upload_date timestamptz NOT NULL DEFAULT now(),
  video_url text,
  teacher_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  created_by uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (content IS NULL OR length(content) <= 12000),
  CHECK (
    (type = 'YouTube Lesson' AND video_url IS NOT NULL AND file_path IS NULL)
    OR (type <> 'YouTube Lesson' AND video_url IS NULL)
  ),
  CHECK (type <> 'PDF Notes' OR file_path IS NOT NULL OR content IS NOT NULL)
);
ALTER TABLE public.learning_materials
  ADD COLUMN IF NOT EXISTS material_id uuid DEFAULT gen_random_uuid(),
  ADD COLUMN IF NOT EXISTS course_id text,
  ADD COLUMN IF NOT EXISTS exam_year text,
  ADD COLUMN IF NOT EXISTS file_name text,
  ADD COLUMN IF NOT EXISTS file_size bigint CHECK (file_size IS NULL OR file_size BETWEEN 0 AND 104857600),
  ADD COLUMN IF NOT EXISTS mime_type text,
  ADD COLUMN IF NOT EXISTS file_url text,
  ADD COLUMN IF NOT EXISTS book_category text CHECK (book_category IS NULL OR book_category IN ('textbook', 'recommendation', 'notes', 'past_exam')),
  ADD COLUMN IF NOT EXISTS source_type text CHECK (source_type IS NULL OR source_type IN ('upload', 'link')),
  ADD COLUMN IF NOT EXISTS upload_date timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS teacher_id uuid REFERENCES public.users(id) ON DELETE CASCADE;
UPDATE public.learning_materials
SET exam_year = chapter
WHERE type IN ('past_exam', 'Past Exam') AND exam_year IS NULL;
ALTER TABLE public.learning_materials
  DROP CONSTRAINT IF EXISTS learning_materials_past_exam_year_check;
ALTER TABLE public.learning_materials
  ADD CONSTRAINT learning_materials_past_exam_year_check
  CHECK (
    type NOT IN ('past_exam', 'Past Exam')
    OR exam_year IN ('2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.')
  ) NOT VALID;
ALTER TABLE public.learning_materials
  DROP CONSTRAINT IF EXISTS learning_materials_past_exam_grade_check;
ALTER TABLE public.learning_materials
  ADD CONSTRAINT learning_materials_past_exam_grade_check
  CHECK (
    type NOT IN ('past_exam', 'Past Exam')
    OR grade = 'Grade 8'
  ) NOT VALID;
ALTER TABLE public.learning_materials
  DROP CONSTRAINT IF EXISTS learning_materials_type_check;
ALTER TABLE public.learning_materials
  ADD CONSTRAINT learning_materials_type_check
  CHECK (type IN ('Textbook', 'Reference Book', 'PDF Notes', 'Past Exam', 'past_exam', 'YouTube Lesson'));
UPDATE public.learning_materials SET course_id = subject WHERE course_id IS NULL;
UPDATE public.learning_materials SET teacher_id = created_by WHERE teacher_id IS NULL;
ALTER TABLE public.learning_materials ALTER COLUMN teacher_id SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_learning_materials_material_id
  ON public.learning_materials(material_id);
CREATE INDEX IF NOT EXISTS idx_learning_materials_course_grade
  ON public.learning_materials(course_id, grade);
CREATE INDEX IF NOT EXISTS idx_learning_materials_subject_grade
  ON public.learning_materials(subject, grade, chapter);
CREATE INDEX IF NOT EXISTS idx_learning_materials_created_by
  ON public.learning_materials(created_by);

CREATE TABLE IF NOT EXISTS public.videos (
  video_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id text NOT NULL REFERENCES public.courses(course_id) ON DELETE CASCADE,
  teacher_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  grade smallint NOT NULL CHECK (grade = 8),
  chapter text NOT NULL CHECK (length(btrim(chapter)) BETWEEN 1 AND 120),
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 160),
  description text CHECK (description IS NULL OR length(description) <= 2000),
  video_url text NOT NULL,
  thumbnail_url text NOT NULL,
  duration_seconds integer CHECK (duration_seconds IS NULL OR duration_seconds BETWEEN 1 AND 86400),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_videos_course_grade_created
  ON public.videos(course_id, grade, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_videos_teacher_created
  ON public.videos(teacher_id, created_at DESC);

INSERT INTO public.videos(
  course_id, teacher_id, grade, chapter, title, description,
  video_url, thumbnail_url, duration_seconds, created_at, updated_at
)
SELECT
  course.course_id,
  material.teacher_id,
  8,
  material.chapter,
  material.title,
  material.content,
  material.video_url,
  'https://img.youtube.com/vi/' ||
    CASE
      WHEN material.video_url ~* 'youtu\.be/[A-Za-z0-9_-]{11}'
        THEN substring(material.video_url from 'youtu\.be/([A-Za-z0-9_-]{11})')
      WHEN material.video_url ~* '[?&]v=[A-Za-z0-9_-]{11}'
        THEN substring(material.video_url from '[?&]v=([A-Za-z0-9_-]{11})')
      WHEN material.video_url ~* '/embed/[A-Za-z0-9_-]{11}'
        THEN substring(material.video_url from '/embed/([A-Za-z0-9_-]{11})')
      ELSE substring(material.video_url from '/shorts/([A-Za-z0-9_-]{11})')
    END || '/hqdefault.jpg',
  NULL,
  material.created_at,
  material.updated_at
FROM public.learning_materials AS material
JOIN public.courses AS course
  ON course.course_name = material.subject
 AND course.grade = material.grade
WHERE material.type = 'YouTube Lesson'
  AND material.video_url IS NOT NULL
  AND material.teacher_id IS NOT NULL
  AND material.grade = 'Grade 8'
  AND (
    material.video_url ~* 'youtu\.be/[A-Za-z0-9_-]{11}'
    OR material.video_url ~* 'youtube\.com/watch\?[^#]*[?&]v=[A-Za-z0-9_-]{11}'
    OR material.video_url ~* 'youtube\.com/(embed|shorts)/[A-Za-z0-9_-]{11}'
  )
  AND NOT EXISTS (
    SELECT 1 FROM public.videos AS existing
    WHERE existing.video_url = material.video_url
      AND existing.teacher_id = material.teacher_id
  );

CREATE TABLE IF NOT EXISTS public.learning_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subject text NOT NULL CHECK (length(btrim(subject)) BETWEEN 1 AND 120),
  grade text NOT NULL CHECK (length(btrim(grade)) BETWEEN 1 AND 40),
  chapter text NOT NULL CHECK (length(btrim(chapter)) BETWEEN 1 AND 120),
  prompt text NOT NULL CHECK (length(btrim(prompt)) BETWEEN 1 AND 2000),
  options jsonb NOT NULL CHECK (jsonb_typeof(options) = 'array' AND jsonb_array_length(options) BETWEEN 2 AND 6),
  correct_index integer NOT NULL CHECK (correct_index >= 0 AND correct_index < jsonb_array_length(options)),
  explanation text CHECK (explanation IS NULL OR length(explanation) <= 4000),
  created_by uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_learning_questions_subject_grade_chapter
  ON public.learning_questions(subject, grade, chapter);
CREATE INDEX IF NOT EXISTS idx_learning_questions_created_by
  ON public.learning_questions(created_by);

CREATE TABLE IF NOT EXISTS public.quiz_attempts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  subject text NOT NULL CHECK (length(btrim(subject)) BETWEEN 1 AND 120),
  assessment text NOT NULL CHECK (length(btrim(assessment)) BETWEEN 1 AND 160),
  score integer NOT NULL CHECK (score >= 0),
  total integer NOT NULL CHECK (total > 0),
  percentage numeric(5, 2) NOT NULL CHECK (percentage >= 0 AND percentage <= 100),
  answers jsonb NOT NULL CHECK (jsonb_typeof(answers) = 'array'),
  review jsonb NOT NULL CHECK (jsonb_typeof(review) = 'array'),
  completed_at timestamptz NOT NULL DEFAULT now(),
  CHECK (score <= total)
);
CREATE INDEX IF NOT EXISTS idx_quiz_attempts_student_completed
  ON public.quiz_attempts(student_user_id, completed_at DESC);

CREATE TABLE IF NOT EXISTS public.study_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  subject text NOT NULL CHECK (length(btrim(subject)) BETWEEN 1 AND 120),
  duration_days integer NOT NULL CHECK (duration_days IN (3, 7)),
  weak_chapters jsonb NOT NULL CHECK (jsonb_typeof(weak_chapters) = 'array' AND jsonb_array_length(weak_chapters) > 0),
  days jsonb NOT NULL CHECK (jsonb_typeof(days) = 'array' AND jsonb_array_length(days) = duration_days),
  assigned_by uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_study_plans_student_created
  ON public.study_plans(student_user_id, created_at DESC);
ALTER TABLE public.study_plans
  ADD COLUMN IF NOT EXISTS teacher_id uuid REFERENCES public.users(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS course_id text REFERENCES public.courses(course_id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS grade smallint CHECK (grade = 8),
  ADD COLUMN IF NOT EXISTS weak_topic text,
  ADD COLUMN IF NOT EXISTS roadmap_content jsonb NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS attached_material_ids jsonb NOT NULL DEFAULT '[]'::jsonb
    CHECK (jsonb_typeof(attached_material_ids) = 'array'),
  ADD COLUMN IF NOT EXISTS attached_video_ids jsonb NOT NULL DEFAULT '[]'::jsonb
    CHECK (jsonb_typeof(attached_video_ids) = 'array'),
  ADD COLUMN IF NOT EXISTS attached_quiz_ids jsonb NOT NULL DEFAULT '[]'::jsonb
    CHECK (jsonb_typeof(attached_quiz_ids) = 'array'),
  ADD COLUMN IF NOT EXISTS teacher_note text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS trigger_score numeric(5, 2)
    CHECK (trigger_score IS NULL OR trigger_score BETWEEN 0 AND 100),
  ADD COLUMN IF NOT EXISTS trigger_assessment text,
  ADD COLUMN IF NOT EXISTS completed_days jsonb NOT NULL DEFAULT '[]'::jsonb
    CHECK (jsonb_typeof(completed_days) = 'array');
UPDATE public.study_plans AS plan
SET teacher_id = CASE
      WHEN author.role = 'Teacher' THEN plan.assigned_by
      ELSE plan.teacher_id
    END,
    roadmap_content = CASE
      WHEN plan.roadmap_content = '[]'::jsonb THEN plan.days
      ELSE plan.roadmap_content
    END,
    weak_topic = coalesce(plan.weak_topic, plan.weak_chapters ->> 0)
FROM public.users AS author
WHERE author.id = plan.assigned_by;
CREATE INDEX IF NOT EXISTS idx_study_plans_teacher_created
  ON public.study_plans(teacher_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.question_explanations (
  question_id uuid PRIMARY KEY REFERENCES public.learning_questions(id) ON DELETE CASCADE,
  explanation text NOT NULL CHECK (length(btrim(explanation)) BETWEEN 1 AND 6000),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.quizzes (
  quiz_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id text NOT NULL REFERENCES public.courses(course_id) ON DELETE RESTRICT,
  teacher_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  grade smallint NOT NULL CHECK (grade = 8),
  exam_type text NOT NULL DEFAULT 'CHAPTER_QUIZ'
    CHECK (exam_type IN ('CHAPTER_QUIZ', 'PAST_EXAM')),
  exam_year text,
  exam_mode text NOT NULL DEFAULT 'practice'
    CHECK (exam_mode IN ('practice', 'mock_exam', 'regional_exam')),
  is_comprehensive boolean NOT NULL DEFAULT false,
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 160),
  chapter text NOT NULL CHECK (length(btrim(chapter)) BETWEEN 1 AND 120),
  duration_minutes integer NOT NULL CHECK (duration_minutes BETWEEN 1 AND 180),
  is_published boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.quizzes
  ADD COLUMN IF NOT EXISTS exam_type text NOT NULL DEFAULT 'CHAPTER_QUIZ',
  ADD COLUMN IF NOT EXISTS exam_year text,
  ADD COLUMN IF NOT EXISTS exam_mode text NOT NULL DEFAULT 'practice',
  ADD COLUMN IF NOT EXISTS is_comprehensive boolean NOT NULL DEFAULT false;
ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_exam_type_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_exam_type_check
  CHECK (exam_type IN ('CHAPTER_QUIZ', 'PAST_EXAM'));
ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_exam_mode_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_exam_mode_check
  CHECK (
    exam_mode IN ('practice', 'mock_exam', 'regional_exam')
    AND (NOT is_comprehensive OR (grade = 8 AND exam_mode = 'mock_exam'))
    AND (exam_mode <> 'regional_exam' OR exam_type = 'PAST_EXAM')
    AND (exam_mode <> 'mock_exam' OR exam_type = 'CHAPTER_QUIZ')
  ) NOT VALID;
ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_past_exam_year_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_past_exam_year_check
  CHECK (
    exam_type <> 'PAST_EXAM'
    OR exam_year IN ('2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.')
    OR NOT is_published
  ) NOT VALID;
ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_past_exam_grade_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_past_exam_grade_check
  CHECK (exam_type <> 'PAST_EXAM' OR grade = 8 OR NOT is_published) NOT VALID;
UPDATE public.quizzes
SET is_published = false, updated_at = now()
WHERE exam_type = 'PAST_EXAM'
  AND (
    grade <> 8
    OR exam_year IS NULL
    OR exam_year NOT IN ('2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.')
  );
CREATE INDEX IF NOT EXISTS idx_quizzes_type_course_grade_published
  ON public.quizzes(exam_type, course_id, grade, is_published);
CREATE INDEX IF NOT EXISTS idx_quizzes_exam_mode_year_grade
  ON public.quizzes(exam_mode, exam_year, grade, is_published);
CREATE INDEX IF NOT EXISTS idx_quizzes_course_grade_published
  ON public.quizzes(course_id, grade, is_published);
CREATE INDEX IF NOT EXISTS idx_quizzes_teacher_created
  ON public.quizzes(teacher_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.questions (
  question_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id uuid NOT NULL REFERENCES public.quizzes(quiz_id) ON DELETE CASCADE,
  question_text text NOT NULL CHECK (length(btrim(question_text)) BETWEEN 1 AND 2000),
  option_a text NOT NULL CHECK (length(btrim(option_a)) BETWEEN 1 AND 500),
  option_b text NOT NULL CHECK (length(btrim(option_b)) BETWEEN 1 AND 500),
  option_c text NOT NULL CHECK (length(btrim(option_c)) BETWEEN 1 AND 500),
  option_d text NOT NULL CHECK (length(btrim(option_d)) BETWEEN 1 AND 500),
  correct_answer text NOT NULL CHECK (correct_answer IN ('A', 'B', 'C', 'D')),
  explanation text CHECK (explanation IS NULL OR length(explanation) <= 4000),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_questions_quiz_created
  ON public.questions(quiz_id, created_at);

CREATE TABLE IF NOT EXISTS public.results (
  result_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  quiz_id uuid NOT NULL REFERENCES public.quizzes(quiz_id) ON DELETE CASCADE,
  score integer NOT NULL CHECK (score >= 0),
  total_questions integer NOT NULL CHECK (total_questions > 0),
  percentage numeric(5, 2) NOT NULL CHECK (percentage BETWEEN 0 AND 100),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  answers jsonb NOT NULL CHECK (jsonb_typeof(answers) = 'array'),
  review jsonb NOT NULL CHECK (jsonb_typeof(review) = 'array'),
  CHECK (score <= total_questions)
);
CREATE INDEX IF NOT EXISTS idx_results_student_submitted
  ON public.results(student_id, submitted_at DESC);
CREATE INDEX IF NOT EXISTS idx_results_quiz_submitted
  ON public.results(quiz_id, submitted_at DESC);

CREATE TABLE IF NOT EXISTS public.performance (
  performance_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  quiz_id uuid NOT NULL REFERENCES public.quizzes(quiz_id) ON DELETE CASCADE,
  course_id text NOT NULL REFERENCES public.courses(course_id) ON DELETE RESTRICT,
  chapter text NOT NULL CHECK (length(btrim(chapter)) BETWEEN 1 AND 120),
  score integer NOT NULL CHECK (score >= 0),
  percentage numeric(5, 2) NOT NULL CHECK (percentage BETWEEN 0 AND 100),
  mastery_level text NOT NULL CHECK (mastery_level IN ('Excellent', 'Good', 'At-Risk')),
  attempts integer NOT NULL CHECK (attempts > 0),
  last_attempt_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (student_id, quiz_id, chapter)
);
CREATE INDEX IF NOT EXISTS idx_performance_student_course
  ON public.performance(student_id, course_id, last_attempt_at DESC);

CREATE TABLE IF NOT EXISTS public.ai_explanations (
  explanation_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  question_id uuid NOT NULL UNIQUE REFERENCES public.questions(question_id) ON DELETE CASCADE,
  student_choice text,
  explanation_text text NOT NULL CHECK (length(btrim(explanation_text)) BETWEEN 1 AND 6000),
  model_used text NOT NULL,
  confidence_score numeric(5, 4) CHECK (
    confidence_score IS NULL OR confidence_score BETWEEN 0 AND 1
  ),
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.ai_explanations
  ADD COLUMN IF NOT EXISTS student_choice text,
  ADD COLUMN IF NOT EXISTS confidence_score numeric(5, 4);
UPDATE public.ai_explanations
SET student_choice = '__legacy__'
WHERE student_choice IS NULL;
ALTER TABLE public.ai_explanations
  ALTER COLUMN student_choice SET DEFAULT '',
  ALTER COLUMN student_choice SET NOT NULL,
  DROP CONSTRAINT IF EXISTS ai_explanations_question_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS idx_ai_explanations_question_choice
  ON public.ai_explanations(question_id, student_choice);

GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.quizzes, public.questions, public.results, public.performance,
  public.ai_explanations
TO service_role;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.performance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_explanations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.quizzes, public.questions, public.results,
  public.performance, public.ai_explanations FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.learning_record_quiz_result(
  p_student_id uuid,
  p_quiz_id uuid,
  p_course_id text,
  p_chapter text,
  p_score integer,
  p_total_questions integer,
  p_answers jsonb,
  p_review jsonb
)
RETURNS SETOF public.results
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  result_row public.results;
  computed_percentage numeric(5, 2);
  computed_mastery text;
  quiz_row public.quizzes;
BEGIN
  SELECT * INTO quiz_row FROM public.quizzes
  WHERE quiz_id = p_quiz_id AND is_published = true;
  IF NOT FOUND OR p_total_questions <= 0 OR p_score < 0 OR p_score > p_total_questions
     OR jsonb_typeof(p_answers) IS DISTINCT FROM 'array'
     OR jsonb_typeof(p_review) IS DISTINCT FROM 'array'
     OR p_total_questions <> jsonb_array_length(p_review)
     OR p_total_questions <> (
       SELECT count(*) FROM public.questions WHERE quiz_id = p_quiz_id
     )
     OR quiz_row.course_id <> p_course_id
     OR NOT EXISTS (
       SELECT 1 FROM public.courses
       WHERE course_id = p_course_id AND grade = 'Grade ' || quiz_row.grade
     )
     OR NOT EXISTS (
       SELECT 1 FROM public.users
       WHERE id = p_student_id AND role = 'Student' AND status = 'Active'
     ) THEN
    RAISE EXCEPTION 'Invalid learning quiz result';
  END IF;

  computed_percentage := round(100.0 * p_score / p_total_questions, 2);
  computed_mastery := CASE
    WHEN computed_percentage < 50 THEN 'At-Risk'
    WHEN computed_percentage >= 80 THEN 'Excellent'
    ELSE 'Good'
  END;

  INSERT INTO public.results(
    student_id, quiz_id, score, total_questions, percentage, answers, review
  ) VALUES (
    p_student_id, p_quiz_id, p_score, p_total_questions,
    computed_percentage, p_answers, p_review
  ) RETURNING * INTO result_row;

  INSERT INTO public.performance(
    student_id, quiz_id, course_id, chapter, score, percentage,
    mastery_level, attempts, last_attempt_at
  ) VALUES (
    p_student_id, p_quiz_id, p_course_id, p_chapter, p_score,
    computed_percentage, computed_mastery, 1, result_row.submitted_at
  )
  ON CONFLICT (student_id, quiz_id, chapter) DO UPDATE SET
    score = EXCLUDED.score,
    percentage = EXCLUDED.percentage,
    mastery_level = EXCLUDED.mastery_level,
    attempts = public.performance.attempts + 1,
    last_attempt_at = EXCLUDED.last_attempt_at;

  INSERT INTO public.student_scores(
    student_user_id, subject, assessment, score, maximum_score, source
  ) SELECT
    p_student_id, c.course_name, quiz_row.title, p_score, p_total_questions, 'quiz'
  FROM public.courses c WHERE c.course_id = p_course_id;

  RETURN NEXT result_row;
END;
$$;
REVOKE ALL ON FUNCTION public.learning_record_quiz_result(uuid, uuid, text, text, integer, integer, jsonb, jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.learning_record_quiz_result(uuid, uuid, text, text, integer, integer, jsonb, jsonb) TO service_role;

INSERT INTO storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'materials',
  'materials',
  true,
  104857600,
  ARRAY[
    'application/pdf',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
  ]
)
ON CONFLICT (id) DO UPDATE
SET public = true,
    file_size_limit = 104857600,
    allowed_mime_types = ARRAY[
      'application/pdf',
      'application/msword',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    ];

INSERT INTO storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
VALUES ('learning-materials', 'learning-materials', false, 104857600, ARRAY['application/pdf'])
ON CONFLICT (id) DO UPDATE
SET public = false, file_size_limit = 104857600, allowed_mime_types = ARRAY['application/pdf'];

GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.learning_materials,
  public.learning_questions,
  public.quiz_attempts,
  public.study_plans,
  public.question_explanations
TO service_role;
GRANT SELECT ON public.courses TO service_role;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.courses FROM anon, authenticated;
ALTER TABLE public.learning_materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.learning_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.question_explanations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.learning_materials, public.learning_questions,
  public.quiz_attempts, public.study_plans, public.question_explanations
  FROM anon, authenticated;

ALTER TABLE public.student_scores
  DROP CONSTRAINT IF EXISTS student_scores_source_check;
ALTER TABLE public.student_scores
  ADD CONSTRAINT student_scores_source_check
  CHECK (source IN ('teacher', 'demo_seed', 'quiz'));

CREATE OR REPLACE FUNCTION public.learning_record_attempt(
  p_student_user_id uuid,
  p_subject text,
  p_assessment text,
  p_score integer,
  p_total integer,
  p_answers jsonb,
  p_review jsonb
)
RETURNS SETOF public.quiz_attempts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE attempt_row public.quiz_attempts;
BEGIN
  IF p_total <= 0 OR p_score < 0 OR p_score > p_total
     OR jsonb_typeof(p_answers) IS DISTINCT FROM 'array'
     OR jsonb_typeof(p_review) IS DISTINCT FROM 'array'
     OR NOT EXISTS (
       SELECT 1 FROM public.users
       WHERE id = p_student_user_id AND role = 'Student' AND status = 'Active'
     ) THEN
    RAISE EXCEPTION 'Invalid learning attempt';
  END IF;

  INSERT INTO public.quiz_attempts(
    student_user_id, subject, assessment, score, total, percentage, answers, review
  ) VALUES (
    p_student_user_id, btrim(p_subject), btrim(p_assessment), p_score, p_total,
    round(100.0 * p_score / p_total, 2), p_answers, p_review
  )
  RETURNING * INTO attempt_row;

  INSERT INTO public.student_scores(
    student_user_id, subject, assessment, score, maximum_score, source
  ) VALUES (
    p_student_user_id, btrim(p_subject), btrim(p_assessment), p_score, p_total, 'quiz'
  );

  RETURN NEXT attempt_row;
END;
$$;
REVOKE ALL ON FUNCTION public.learning_record_attempt(uuid, text, text, integer, integer, jsonb, jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.learning_record_attempt(uuid, text, text, integer, integer, jsonb, jsonb) TO service_role;

CREATE OR REPLACE FUNCTION public.admin_create_backup(p_admin_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  backup_id uuid;
  backup_time timestamptz;
  counts jsonb;
  snapshot jsonb;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.users
    WHERE id = p_admin_user_id AND role = 'Admin' AND status = 'Active'
  ) THEN
    RAISE EXCEPTION 'Active administrator required';
  END IF;

  SELECT jsonb_build_object(
    'users', (SELECT count(*) FROM public.users),
    'student_profiles', (SELECT count(*) FROM public.student_profiles),
    'teacher_profiles', (SELECT count(*) FROM public.teacher_profiles),
    'parent_profiles', (SELECT count(*) FROM public.parent_profiles),
    'admin_profiles', (SELECT count(*) FROM public.admin_profiles),
    'parent_student_links', (SELECT count(*) FROM public.parent_student_links),
    'registration_idempotency', (SELECT count(*) FROM public.registration_idempotency),
    'student_scores', (SELECT count(*) FROM public.student_scores),
    'admin_verification_events', (SELECT count(*) FROM public.admin_verification_events),
    'platform_settings', (SELECT count(*) FROM public.platform_settings),
    'learning_materials', (SELECT count(*) FROM public.learning_materials),
    'courses', (SELECT count(*) FROM public.courses),
    'learning_questions', (SELECT count(*) FROM public.learning_questions),
    'quiz_attempts', (SELECT count(*) FROM public.quiz_attempts),
    'study_plans', (SELECT count(*) FROM public.study_plans),
    'question_explanations', (SELECT count(*) FROM public.question_explanations)
  ) INTO counts;

  SELECT jsonb_build_object(
    'users', coalesce((SELECT jsonb_agg(jsonb_build_object(
      'id', id, 'firebase_uid', firebase_uid, 'role', role, 'full_name', full_name,
      'username', username, 'school', school, 'status', status,
      'created_at', created_at, 'updated_at', updated_at,
      'must_change_password', must_change_password
    )) FROM public.users), '[]'::jsonb),
    'student_profiles', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT user_id, grade_section, gender FROM public.student_profiles) row_data), '[]'::jsonb),
    'teacher_profiles', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT user_id, department, specialization FROM public.teacher_profiles) row_data), '[]'::jsonb),
    'admin_profiles', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT user_id FROM public.admin_profiles) row_data), '[]'::jsonb),
    'parent_student_links', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, parent_user_id, student_user_id, status, created_at, updated_at
        FROM public.parent_student_links) row_data), '[]'::jsonb),
    'student_scores', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, student_user_id, subject, assessment, score, maximum_score,
        source, recorded_at FROM public.student_scores) row_data), '[]'::jsonb),
    'admin_verification_events', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, admin_user_id, target_user_id, action, details, created_at
        FROM public.admin_verification_events) row_data), '[]'::jsonb),
    'learning_materials', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, material_id, course_id, title, type, subject, grade, chapter,
        content, file_path, file_name, file_size, mime_type, file_url, book_category,
        source_type, upload_date, video_url, teacher_id, created_by, created_at, updated_at
        FROM public.learning_materials) row_data), '[]'::jsonb),
    'learning_questions', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, subject, grade, chapter, prompt, options, correct_index,
        explanation, created_by, created_at, updated_at
        FROM public.learning_questions) row_data), '[]'::jsonb),
    'quiz_attempts', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, student_user_id, subject, assessment, score, total,
        percentage, answers, review, completed_at FROM public.quiz_attempts) row_data), '[]'::jsonb),
    'study_plans', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, student_user_id, subject, duration_days, weak_chapters,
        days, assigned_by, created_at FROM public.study_plans) row_data), '[]'::jsonb),
    'question_explanations', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT question_id, explanation, updated_at
        FROM public.question_explanations) row_data), '[]'::jsonb),
    'platform_settings', coalesce((SELECT to_jsonb(row_data)
      FROM (SELECT at_risk_threshold, approval_required, session_cache_minutes, updated_at
        FROM public.platform_settings WHERE id = 1) row_data), '{}'::jsonb)
  ) INTO snapshot;

  INSERT INTO public.admin_backups(created_by, record_counts, snapshot)
  VALUES (p_admin_user_id, counts, snapshot)
  RETURNING id, created_at INTO backup_id, backup_time;

  RETURN jsonb_build_object(
    'id', backup_id,
    'createdAt', backup_time,
    'recordCounts', counts
  );
END;
$$;
REVOKE ALL ON FUNCTION public.admin_create_backup(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_backup(uuid) TO service_role;
