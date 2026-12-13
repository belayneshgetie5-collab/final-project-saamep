-- Sealed regional attempts are readable only after an administrator releases them.
BEGIN;

ALTER TABLE public.quiz_attempts
  ADD COLUMN IF NOT EXISTS quiz_id uuid REFERENCES public.quizzes(quiz_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS exam_mode text NOT NULL DEFAULT 'practice',
  ADD COLUMN IF NOT EXISTS exam_year text,
  ADD COLUMN IF NOT EXISTS release_status text NOT NULL DEFAULT 'released',
  ADD COLUMN IF NOT EXISTS published_by_admin_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS published_at timestamptz,
  ADD COLUMN IF NOT EXISTS released_by uuid REFERENCES public.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS released_at timestamptz;

ALTER TABLE public.quiz_attempts
  DROP CONSTRAINT IF EXISTS quiz_attempts_exam_mode_check,
  DROP CONSTRAINT IF EXISTS quiz_attempts_exam_year_check,
  DROP CONSTRAINT IF EXISTS quiz_attempts_release_status_check,
  DROP CONSTRAINT IF EXISTS quiz_attempts_regional_release_check;
UPDATE public.quiz_attempts
SET release_status = 'published',
    published_by_admin_id = COALESCE(published_by_admin_id, released_by),
    published_at = COALESCE(published_at, released_at)
WHERE exam_mode = 'regional_exam' AND release_status = 'released';

ALTER TABLE public.quiz_attempts
  ADD CONSTRAINT quiz_attempts_exam_mode_check
    CHECK (exam_mode IN ('practice', 'mock_exam', 'regional_exam')),
  ADD CONSTRAINT quiz_attempts_exam_year_check
    CHECK (exam_year IS NULL OR exam_year IN (
      '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
    )),
  ADD CONSTRAINT quiz_attempts_release_status_check
    CHECK (release_status IN ('pending_release', 'published', 'released')),
  ADD CONSTRAINT quiz_attempts_regional_release_check
    CHECK (
      (exam_mode = 'regional_exam'
        AND exam_year IS NOT NULL
        AND release_status IN ('pending_release', 'published'))
      OR (exam_mode <> 'regional_exam' AND release_status = 'released')
    );
CREATE INDEX IF NOT EXISTS idx_quiz_attempts_regional_release
  ON public.quiz_attempts(release_status, exam_year, subject, completed_at DESC)
  WHERE exam_mode = 'regional_exam';

ALTER TABLE public.student_profiles
  ADD COLUMN IF NOT EXISTS roll_no text;
ALTER TABLE public.student_profiles
  DROP CONSTRAINT IF EXISTS student_profiles_roll_no_check;
ALTER TABLE public.student_profiles
  ADD CONSTRAINT student_profiles_roll_no_check
    CHECK (roll_no IS NULL OR length(btrim(roll_no)) BETWEEN 1 AND 80);
CREATE UNIQUE INDEX IF NOT EXISTS idx_student_profiles_roll_no
  ON public.student_profiles(lower(roll_no))
  WHERE roll_no IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.official_regional_results (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  student_username text NOT NULL,
  roll_no text,
  student_user_id uuid REFERENCES public.users(id) ON DELETE CASCADE,
  exam_year text NOT NULL CHECK (exam_year IN (
    '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
  )),
  subject text NOT NULL CHECK (subject IN (
    'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
    'Citizenship', 'አማርኛ'
  )),
  score integer NOT NULL CHECK (score >= 0),
  total_questions integer NOT NULL CHECK (total_questions > 0),
  percentage numeric(5, 2) NOT NULL CHECK (percentage BETWEEN 0 AND 100),
  status text NOT NULL CHECK (status IN ('Promoted', 'Needs Support')),
  release_status text NOT NULL DEFAULT 'published' CHECK (release_status = 'published'),
  published_by_admin_id uuid NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
  published_at timestamptz NOT NULL DEFAULT now(),
  released_by uuid REFERENCES public.users(id) ON DELETE RESTRICT,
  released_at timestamptz,
  source text NOT NULL CHECK (source IN ('admin_upload', 'submitted_exam')),
  source_attempt_id uuid REFERENCES public.quiz_attempts(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (score <= total_questions),
  CONSTRAINT official_regional_results_student_year_subject_key
    UNIQUE (student_id, exam_year, subject)
);
ALTER TABLE public.official_regional_results
  ADD COLUMN IF NOT EXISTS student_id uuid REFERENCES public.users(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS student_username text,
  ADD COLUMN IF NOT EXISTS roll_no text,
  ADD COLUMN IF NOT EXISTS status text,
  ADD COLUMN IF NOT EXISTS release_status text NOT NULL DEFAULT 'published',
  ADD COLUMN IF NOT EXISTS published_by_admin_id uuid REFERENCES public.users(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS published_at timestamptz,
  ADD COLUMN IF NOT EXISTS student_user_id uuid REFERENCES public.users(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS released_by uuid REFERENCES public.users(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS released_at timestamptz;
ALTER TABLE public.official_regional_results
  DROP CONSTRAINT IF EXISTS official_regional_results_source_check;
UPDATE public.official_regional_results AS result
SET student_id = COALESCE(result.student_id, result.student_user_id),
    student_user_id = COALESCE(result.student_user_id, result.student_id),
    student_username = COALESCE(result.student_username, student.username),
    roll_no = COALESCE(result.roll_no, profile.roll_no),
    status = COALESCE(result.status,
      CASE WHEN result.score * 2 >= result.total_questions
        THEN 'Promoted' ELSE 'Needs Support' END),
    release_status = 'published',
    published_by_admin_id = COALESCE(result.published_by_admin_id, result.released_by),
    published_at = COALESCE(result.published_at, result.released_at, now()),
    released_by = COALESCE(result.released_by, result.published_by_admin_id),
    released_at = COALESCE(result.released_at, result.published_at, now()),
    source = CASE result.source
      WHEN 'attempt' THEN 'submitted_exam'
      WHEN 'upload' THEN 'admin_upload'
      ELSE result.source
    END
FROM public.users AS student
LEFT JOIN public.student_profiles AS profile ON profile.user_id = student.id
WHERE student.id = COALESCE(result.student_id, result.student_user_id);
ALTER TABLE public.official_regional_results
  ALTER COLUMN student_id SET NOT NULL,
  ALTER COLUMN student_username SET NOT NULL,
  ALTER COLUMN status SET NOT NULL,
  ALTER COLUMN published_by_admin_id SET NOT NULL,
  ALTER COLUMN published_at SET NOT NULL,
  ALTER COLUMN release_status SET NOT NULL;
ALTER TABLE public.official_regional_results
  DROP CONSTRAINT IF EXISTS official_regional_results_source_check,
  DROP CONSTRAINT IF EXISTS official_regional_results_status_check,
  DROP CONSTRAINT IF EXISTS official_regional_results_release_status_check;
ALTER TABLE public.official_regional_results
  ADD CONSTRAINT official_regional_results_source_check
    CHECK (source IN ('admin_upload', 'submitted_exam')),
  ADD CONSTRAINT official_regional_results_status_check
    CHECK (status IN ('Promoted', 'Needs Support')),
  ADD CONSTRAINT official_regional_results_release_status_check
    CHECK (release_status = 'published');
CREATE UNIQUE INDEX IF NOT EXISTS idx_official_regional_results_student_year_subject
  ON public.official_regional_results(student_id, exam_year, subject);
CREATE INDEX IF NOT EXISTS idx_official_regional_results_student_released
  ON public.official_regional_results(student_id, published_at DESC);

CREATE OR REPLACE FUNCTION public.validate_regional_quiz_attempt()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  student_role text;
  student_school text;
  student_grade text;
  admin_role text;
  admin_status text;
BEGIN
  IF NEW.exam_mode <> 'regional_exam' THEN
    NEW.release_status := 'released';
    RETURN NEW;
  END IF;
  IF NEW.subject NOT IN (
    'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
    'Citizenship', 'አማርኛ'
  ) OR NEW.exam_year NOT IN (
    '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
  ) THEN
    RAISE EXCEPTION 'Regional attempts are limited to the supported Grade 8 subjects and years';
  END IF;
  SELECT u.role, u.school, p.grade_section
    INTO student_role, student_school, student_grade
  FROM public.users AS u
  JOIN public.student_profiles AS p ON p.user_id = u.id
  WHERE u.id = NEW.student_user_id;
  IF student_role IS DISTINCT FROM 'Student'
     OR student_school IS DISTINCT FROM 'MAU Community School'
     OR student_grade IS NULL
     OR student_grade !~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$' THEN
    RAISE EXCEPTION 'Regional attempts are limited to MAU Community School Grade 8 students';
  END IF;
  IF NEW.release_status = 'pending_release' THEN
    IF NEW.published_by_admin_id IS NOT NULL OR NEW.published_at IS NOT NULL
       OR NEW.released_by IS NOT NULL OR NEW.released_at IS NOT NULL THEN
      RAISE EXCEPTION 'Pending regional attempts cannot contain release metadata';
    END IF;
  ELSE
    NEW.published_by_admin_id := COALESCE(NEW.published_by_admin_id, NEW.released_by);
    NEW.published_at := COALESCE(NEW.published_at, NEW.released_at, now());
    SELECT role, status INTO admin_role, admin_status
    FROM public.users WHERE id = NEW.published_by_admin_id;
    IF admin_role IS DISTINCT FROM 'Admin'
       OR admin_status IS DISTINCT FROM 'Active'
       OR NEW.published_at IS NULL THEN
      RAISE EXCEPTION 'Published regional attempts require an active administrator and publication time';
    END IF;
    NEW.release_status := 'published';
    NEW.released_by := NEW.published_by_admin_id;
    NEW.released_at := NEW.published_at;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_validate_regional_quiz_attempt
  ON public.quiz_attempts;
CREATE TRIGGER trg_validate_regional_quiz_attempt
  BEFORE INSERT OR UPDATE ON public.quiz_attempts
  FOR EACH ROW EXECUTE FUNCTION public.validate_regional_quiz_attempt();

CREATE OR REPLACE FUNCTION public.validate_official_regional_result()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  student_role text;
  student_school text;
  student_grade text;
  admin_role text;
  admin_status text;
BEGIN
  NEW.student_id := COALESCE(NEW.student_id, NEW.student_user_id);
  NEW.student_user_id := NEW.student_id;
  NEW.published_by_admin_id := COALESCE(NEW.published_by_admin_id, NEW.released_by);
  NEW.published_at := COALESCE(NEW.published_at, NEW.released_at, now());
  NEW.release_status := 'published';
  NEW.released_by := NEW.published_by_admin_id;
  NEW.released_at := NEW.published_at;
  SELECT u.role, u.school, p.grade_section
    INTO student_role, student_school, student_grade
  FROM public.users AS u
  JOIN public.student_profiles AS p ON p.user_id = u.id
  WHERE u.id = NEW.student_id;
  IF student_role IS DISTINCT FROM 'Student'
     OR student_school IS DISTINCT FROM 'MAU Community School'
     OR student_grade IS NULL
     OR student_grade !~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$' THEN
    RAISE EXCEPTION 'Regional results are limited to MAU Community School Grade 8 students';
  END IF;
  SELECT role, status INTO admin_role, admin_status
  FROM public.users WHERE id = NEW.published_by_admin_id;
  IF admin_role IS DISTINCT FROM 'Admin' OR admin_status IS DISTINCT FROM 'Active' THEN
    RAISE EXCEPTION 'An active administrator must release regional results';
  END IF;
  SELECT username INTO NEW.student_username
  FROM public.users WHERE id = NEW.student_id;
  SELECT roll_no INTO NEW.roll_no
  FROM public.student_profiles WHERE user_id = NEW.student_id;
  NEW.status := CASE WHEN NEW.score * 2 >= NEW.total_questions
    THEN 'Promoted' ELSE 'Needs Support' END;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_validate_official_regional_result
  ON public.official_regional_results;
CREATE TRIGGER trg_validate_official_regional_result
  BEFORE INSERT OR UPDATE ON public.official_regional_results
  FOR EACH ROW EXECUTE FUNCTION public.validate_official_regional_result();

ALTER TABLE public.official_regional_results ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.official_regional_results FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.official_regional_results TO service_role;

CREATE OR REPLACE FUNCTION public.publish_regional_attempts(
  p_attempt_ids uuid[],
  p_admin_user_id uuid
)
RETURNS SETOF public.quiz_attempts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  admin_role text;
  admin_status text;
  attempt_row public.quiz_attempts;
BEGIN
  SELECT role, status INTO admin_role, admin_status
  FROM public.users WHERE id = p_admin_user_id;
  IF admin_role IS DISTINCT FROM 'Admin' OR admin_status IS DISTINCT FROM 'Active' THEN
    RAISE EXCEPTION 'An active administrator is required to publish regional results';
  END IF;
  IF p_attempt_ids IS NULL OR cardinality(p_attempt_ids) > 500 THEN
    RAISE EXCEPTION 'A bounded list of regional attempts is required';
  END IF;
  FOR attempt_row IN
    UPDATE public.quiz_attempts
    SET release_status = 'published',
        published_by_admin_id = p_admin_user_id,
        published_at = now(),
        released_by = p_admin_user_id,
        released_at = now()
    WHERE id = ANY(p_attempt_ids)
      AND exam_mode = 'regional_exam'
      AND release_status = 'pending_release'
    RETURNING *
  LOOP
    INSERT INTO public.official_regional_results(
      student_id, student_user_id, exam_year, subject, score, total_questions,
      percentage, published_by_admin_id, published_at, released_by, released_at,
      release_status, source, source_attempt_id
    ) VALUES (
      attempt_row.student_user_id, attempt_row.student_user_id,
      attempt_row.exam_year, attempt_row.subject,
      attempt_row.score, attempt_row.total, attempt_row.percentage,
      p_admin_user_id, attempt_row.published_at, p_admin_user_id,
      attempt_row.published_at, 'published', 'submitted_exam', attempt_row.id
    )
    ON CONFLICT (student_id, exam_year, subject)
    DO UPDATE SET
      score = EXCLUDED.score,
      total_questions = EXCLUDED.total_questions,
      percentage = EXCLUDED.percentage,
      status = EXCLUDED.status,
      student_username = EXCLUDED.student_username,
      roll_no = EXCLUDED.roll_no,
      release_status = 'published',
      published_by_admin_id = EXCLUDED.published_by_admin_id,
      published_at = EXCLUDED.published_at,
      released_by = EXCLUDED.published_by_admin_id,
      released_at = EXCLUDED.published_at,
      source = EXCLUDED.source,
      source_attempt_id = EXCLUDED.source_attempt_id,
      updated_at = now();
    RETURN NEXT attempt_row;
  END LOOP;
  RETURN;
END;
$$;
REVOKE ALL ON FUNCTION public.publish_regional_attempts(uuid[], uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.publish_regional_attempts(uuid[], uuid)
  TO service_role;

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
    'official_regional_results', (SELECT count(*) FROM public.official_regional_results),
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
      FROM (SELECT user_id, grade_section, gender, roll_no FROM public.student_profiles) row_data), '[]'::jsonb),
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
      FROM (SELECT id, student_user_id, quiz_id, subject, assessment, score, total,
        percentage, answers, review, completed_at, exam_mode, exam_year,
        release_status, published_by_admin_id, published_at, released_by, released_at
        FROM public.quiz_attempts) row_data), '[]'::jsonb),
    'official_regional_results', coalesce((SELECT jsonb_agg(to_jsonb(row_data))
      FROM (SELECT id, student_id, student_username, roll_no, status, release_status,
        student_user_id, exam_year, subject, score, total_questions, percentage,
        published_by_admin_id, published_at, released_by, released_at, source,
        source_attempt_id, created_at, updated_at
        FROM public.official_regional_results) row_data), '[]'::jsonb),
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
REVOKE ALL ON FUNCTION public.admin_create_backup(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_backup(uuid) TO service_role;

COMMIT;
