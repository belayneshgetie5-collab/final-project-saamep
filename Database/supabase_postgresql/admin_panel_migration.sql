-- Admin panel persistence: student performance, platform settings, and backups.
-- Apply after auth_and_users_schema.sql using the Supabase project owner.

ALTER TABLE public.student_profiles
  ADD COLUMN IF NOT EXISTS gender text
    CHECK (gender IS NULL OR gender IN ('Female', 'Male', 'Other', 'Prefer not to say'));
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS must_change_password boolean NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS public.admin_verification_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_user_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  target_user_id text NOT NULL,
  action text NOT NULL CHECK (action IN ('approved', 'rejected')),
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_admin_verification_events_created
  ON public.admin_verification_events(created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS idx_admin_verification_events_target_action
  ON public.admin_verification_events(target_user_id, action);

CREATE TABLE IF NOT EXISTS public.student_scores (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  subject text NOT NULL CHECK (length(btrim(subject)) BETWEEN 1 AND 120),
  assessment text NOT NULL CHECK (length(btrim(assessment)) BETWEEN 1 AND 160),
  score numeric(8, 2) NOT NULL CHECK (score >= 0),
  maximum_score numeric(8, 2) NOT NULL CHECK (maximum_score > 0),
  source text NOT NULL DEFAULT 'teacher' CHECK (source IN ('teacher', 'demo_seed')),
  recorded_at timestamptz NOT NULL DEFAULT now(),
  CHECK (score <= maximum_score)
);
CREATE INDEX IF NOT EXISTS idx_student_scores_student_recorded
  ON public.student_scores(student_user_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_student_scores_recorded
  ON public.student_scores(recorded_at DESC);

CREATE TABLE IF NOT EXISTS public.platform_settings (
  id smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  at_risk_threshold integer NOT NULL DEFAULT 50 CHECK (at_risk_threshold BETWEEN 0 AND 100),
  approval_required boolean NOT NULL DEFAULT true,
  session_cache_minutes integer NOT NULL DEFAULT 1440 CHECK (session_cache_minutes BETWEEN 5 AND 10080),
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES public.users(id) ON DELETE SET NULL
);
INSERT INTO public.platform_settings(id) VALUES (1) ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.admin_backups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by uuid REFERENCES public.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  record_counts jsonb NOT NULL,
  snapshot jsonb NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_admin_backups_created_at
  ON public.admin_backups(created_at DESC);

DROP FUNCTION IF EXISTS public.admin_create_teacher(text, text, text, text, text, text, text);
CREATE OR REPLACE FUNCTION public.admin_create_teacher(
  p_firebase_uid text,
  p_full_name text,
  p_username text,
  p_email text,
  p_school text,
  p_security_question text,
  p_security_answer_hash text,
  p_department text
)
RETURNS SETOF public.users
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE new_user_id uuid;
BEGIN
  IF p_firebase_uid IS NULL OR length(btrim(p_firebase_uid)) = 0
     OR p_school IS DISTINCT FROM 'MAU Community School'
     OR p_username IS NULL OR p_username !~ '^[a-z0-9._-]{3,32}$'
     OR p_email IS NULL OR p_email <> lower(p_email)
     OR p_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
     OR p_full_name IS NULL OR length(btrim(p_full_name)) NOT BETWEEN 1 AND 120
     OR p_security_question IS NULL OR length(btrim(p_security_question)) NOT BETWEEN 1 AND 200
     OR p_security_answer_hash IS NULL OR length(p_security_answer_hash) < 20
     OR p_department NOT IN (
       'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
       'Citizenship', 'አማርኛ'
     ) THEN
    RAISE EXCEPTION 'Invalid teacher account fields';
  END IF;

  INSERT INTO public.users(
    firebase_uid, role, full_name, username, email, school, status,
    security_question, security_answer_hash, must_change_password
  ) VALUES (
    p_firebase_uid, 'Teacher', btrim(p_full_name), p_username, p_email, p_school, 'Active',
    btrim(p_security_question), p_security_answer_hash, true
  ) RETURNING id INTO new_user_id;

  INSERT INTO public.teacher_profiles(user_id, department, specialization)
    VALUES (new_user_id, p_department, p_department);
  RETURN QUERY SELECT * FROM public.users WHERE id = new_user_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_create_parent_student_link(
  p_parent_user_id uuid,
  p_student_user_id uuid
)
RETURNS SETOF public.parent_student_links
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE link_id uuid;
DECLARE v_student_username text;
DECLARE v_parent_id_code text;
BEGIN
  SELECT s.username, parent.parent_id_code
    INTO v_student_username, v_parent_id_code
    FROM public.users parent
    JOIN public.users s ON s.id = p_student_user_id
    JOIN public.student_profiles profile ON profile.user_id = s.id
    WHERE parent.id = p_parent_user_id
      AND parent.role = 'Parent' AND s.role = 'Student'
      AND parent.school = s.school
      AND profile.grade_section ~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$';
  IF v_student_username IS NULL THEN
    RAISE EXCEPTION 'Invalid parent-student pair';
  END IF;
  UPDATE public.parent_student_links
    SET student_user_id = p_student_user_id,
        student_username = v_student_username,
        parent_id_code = COALESCE(v_parent_id_code, 'UNKNOWN'),
        status = 'Pending',
        updated_at = now()
    WHERE parent_user_id = p_parent_user_id
      AND student_user_id IS NULL
      AND lower(parent_student_links.student_username) = lower(v_student_username)
    RETURNING id INTO link_id;
  IF link_id IS NOT NULL THEN
    RETURN QUERY SELECT * FROM public.parent_student_links WHERE id = link_id;
    RETURN;
  END IF;
  INSERT INTO public.parent_student_links AS existing(
    parent_user_id, student_user_id, student_username, parent_id_code, status
  )
  VALUES (p_parent_user_id, p_student_user_id, v_student_username, COALESCE(v_parent_id_code, 'UNKNOWN'), 'Pending')
  ON CONFLICT (parent_user_id, student_user_id)
  DO UPDATE SET
    status = CASE
      WHEN existing.status = 'Active' THEN existing.status
      ELSE 'Pending'
    END,
    updated_at = now()
  RETURNING id INTO link_id;
  RETURN QUERY SELECT * FROM public.parent_student_links WHERE id = link_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_analytics(p_at_risk_threshold integer)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH role_counts AS (
    SELECT
      count(*) FILTER (WHERE role = 'Student') AS students,
      count(*) FILTER (WHERE role = 'Student' AND status = 'Active') AS active_students,
      count(*) FILTER (WHERE role = 'Student' AND status = 'Pending') AS pending_students,
      count(*) FILTER (WHERE role = 'Teacher') AS teachers,
      count(*) FILTER (WHERE role = 'Parent') AS parents,
      count(*) FILTER (WHERE role = 'Admin') AS admins
    FROM public.users
    WHERE school = 'MAU Community School'
  ),
  student_averages AS (
    SELECT u.id, avg((s.score / s.maximum_score) * 100.0) AS average
    FROM public.users u
    JOIN public.student_scores s ON s.student_user_id = u.id AND s.source = 'quiz'
    WHERE u.role = 'Student' AND u.school = 'MAU Community School'
    GROUP BY u.id
  ),
  score_totals AS (
    SELECT count(*) AS total_scores,
      coalesce(avg((s.score / s.maximum_score) * 100.0), 0) AS average_score
    FROM public.student_scores s
    JOIN public.users u ON u.id = s.student_user_id
    WHERE u.role = 'Student' AND u.school = 'MAU Community School'
      AND s.source = 'quiz'
  ),
  gender_scores AS (
    SELECT coalesce(profile.gender, 'Not reported') AS gender,
      round(avg((s.score / s.maximum_score) * 100.0))::integer AS average
    FROM public.student_scores s
    JOIN public.users u ON u.id = s.student_user_id
    LEFT JOIN public.student_profiles profile ON profile.user_id = u.id
    WHERE u.role = 'Student' AND u.school = 'MAU Community School'
      AND s.source = 'quiz'
    GROUP BY coalesce(profile.gender, 'Not reported')
  ),
  grade_counts AS (
    SELECT
      count(*) FILTER (WHERE average >= 80 AND average >= p_at_risk_threshold) AS excellent,
      count(*) FILTER (WHERE average >= p_at_risk_threshold AND average < 80) AS good,
      count(*) FILTER (WHERE average < p_at_risk_threshold) AS at_risk,
      count(*) AS scored_students
    FROM student_averages
  )
  SELECT jsonb_build_object(
    'totalStudents', role_counts.students,
    'activeStudents', role_counts.active_students,
    'pendingStudents', role_counts.pending_students,
    'totalTeachers', role_counts.teachers,
    'totalParents', role_counts.parents,
    'totalAdmins', role_counts.admins,
    'averageScore', round(score_totals.average_score)::integer,
    'excellentPercent', CASE WHEN grade_counts.scored_students = 0 THEN 0
      ELSE round(100.0 * grade_counts.excellent / grade_counts.scored_students)::integer END,
    'goodPercent', CASE WHEN grade_counts.scored_students = 0 THEN 0
      ELSE round(100.0 * grade_counts.good / grade_counts.scored_students)::integer END,
    'atRiskPercent', CASE WHEN grade_counts.scored_students = 0 THEN 0
      ELSE round(100.0 * grade_counts.at_risk / grade_counts.scored_students)::integer END,
    'scoredStudents', grade_counts.scored_students,
    'totalScores', score_totals.total_scores,
    'genderPerformance', coalesce(
      (SELECT jsonb_object_agg(gender, average) FROM gender_scores),
      '{}'::jsonb
    )
  )
  FROM role_counts, score_totals, grade_counts;
$$;

CREATE OR REPLACE FUNCTION public.admin_seed_demo_scores()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE inserted_count integer;
BEGIN
  INSERT INTO public.student_scores(
    student_user_id, subject, assessment, score, maximum_score, source
  )
  SELECT s.id, samples.subject, 'Initial diagnostic', samples.score, 100, 'demo_seed'
  FROM public.users s
  CROSS JOIN (VALUES
    ('Mathematics', 78::numeric),
    ('General Science', 64::numeric),
    ('English', 86::numeric)
  ) AS samples(subject, score)
  WHERE s.role = 'Student'
    AND s.school = 'MAU Community School'
    AND NOT EXISTS (
      SELECT 1 FROM public.student_scores existing
      WHERE existing.student_user_id = s.id
    );
  GET DIAGNOSTICS inserted_count = ROW_COUNT;
  RETURN inserted_count;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reset_demo_scores()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE removed_count integer;
BEGIN
  DELETE FROM public.student_scores WHERE source = 'demo_seed';
  GET DIAGNOSTICS removed_count = ROW_COUNT;
  RETURN removed_count;
END;
$$;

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
    'platform_settings', (SELECT count(*) FROM public.platform_settings)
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

ALTER TABLE public.student_scores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_backups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_verification_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.student_scores, public.platform_settings, public.admin_backups,
  public.admin_verification_events
  FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.student_scores,
  public.platform_settings, public.admin_backups,
  public.admin_verification_events TO service_role;
REVOKE ALL ON FUNCTION public.admin_create_teacher(text, text, text, text, text, text, text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_teacher(text, text, text, text, text, text, text, text)
  TO service_role;
REVOKE ALL ON FUNCTION public.admin_create_parent_student_link(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_parent_student_link(uuid, uuid)
  TO service_role;
REVOKE ALL ON FUNCTION public.admin_get_analytics(integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_analytics(integer) TO service_role;
REVOKE ALL ON FUNCTION public.admin_seed_demo_scores() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_seed_demo_scores() TO service_role;
REVOKE ALL ON FUNCTION public.admin_reset_demo_scores() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_reset_demo_scores() TO service_role;
REVOKE ALL ON FUNCTION public.admin_create_backup(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_backup(uuid) TO service_role;
