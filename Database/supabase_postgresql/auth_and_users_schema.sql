-- Run as the Supabase project owner. Firebase Functions uses the service-role
-- secret; Flutter must not query or mutate these tables directly.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS public.users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  firebase_uid text NOT NULL UNIQUE,
  role text NOT NULL CHECK (role IN ('Student', 'Teacher', 'Parent', 'Admin')),
  full_name text NOT NULL CHECK (length(btrim(full_name)) BETWEEN 1 AND 120),
  username text NOT NULL CHECK (username = lower(username) AND username ~ '^[a-z0-9._-]{3,32}$'),
  email text NOT NULL CHECK (email = lower(email) AND length(email) <= 254),
  school text NOT NULL DEFAULT 'MAU Community School'
    CHECK (school = 'MAU Community School'),
  status text NOT NULL DEFAULT 'Pending'
    CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected')),
  security_question text NOT NULL CHECK (length(btrim(security_question)) BETWEEN 1 AND 200),
  security_answer_hash text NOT NULL CHECK (length(security_answer_hash) >= 20),
  parent_id_code text CHECK (parent_id_code IS NULL OR length(btrim(parent_id_code)) BETWEEN 1 AND 80),
  preferred_language text NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en', 'am')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS email text;
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS parent_id_code text,
  ADD COLUMN IF NOT EXISTS preferred_language text NOT NULL DEFAULT 'en';
UPDATE public.users
SET email = lower(username) || '@auth.saamep.invalid'
WHERE email IS NULL;
ALTER TABLE public.users ALTER COLUMN email SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_unique ON public.users (lower(username));
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email_unique ON public.users (lower(email));
CREATE INDEX IF NOT EXISTS idx_users_role_status ON public.users (role, status);
CREATE INDEX IF NOT EXISTS idx_users_school_role ON public.users (school, role);

-- Role-specific extensions share users.id; Student grade/section is mandatory.
CREATE TABLE IF NOT EXISTS public.student_profiles (
  user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  grade_section text NOT NULL CHECK (
    length(btrim(grade_section)) BETWEEN 1 AND 80
    AND grade_section ~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$'
  ),
  gender text CHECK (gender IS NULL OR gender IN ('Female', 'Male', 'Other', 'Prefer not to say')),
  proof_reference text CHECK (proof_reference IS NULL OR length(btrim(proof_reference)) BETWEEN 1 AND 255),
  parent_id text CHECK (parent_id IS NULL OR length(btrim(parent_id)) BETWEEN 1 AND 80),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.student_profiles
  ADD COLUMN IF NOT EXISTS gender text,
  ADD COLUMN IF NOT EXISTS proof_reference text,
  ADD COLUMN IF NOT EXISTS parent_id text;
CREATE TABLE IF NOT EXISTS public.teacher_profiles (
  user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  department text CHECK (department IS NULL OR length(btrim(department)) <= 120),
  specialization text CHECK (specialization IS NULL OR specialization IN (
    'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
    'Citizenship', 'አማርኛ'
  )),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS public.parent_profiles (
  user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  parent_id text,
  relation text NOT NULL DEFAULT 'Guardian'
    CHECK (length(btrim(relation)) BETWEEN 1 AND 80),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.parent_profiles ADD COLUMN IF NOT EXISTS parent_id text;
CREATE UNIQUE INDEX IF NOT EXISTS idx_parent_profiles_parent_id_unique
  ON public.parent_profiles(lower(parent_id))
  WHERE parent_id IS NOT NULL;
CREATE TABLE IF NOT EXISTS public.admin_profiles (
  user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION public.validate_role_profile()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
  expected_role text;
  actual_role text;
BEGIN
  expected_role := CASE TG_TABLE_NAME
    WHEN 'student_profiles' THEN 'Student'
    WHEN 'teacher_profiles' THEN 'Teacher'
    WHEN 'parent_profiles' THEN 'Parent'
    WHEN 'admin_profiles' THEN 'Admin'
    ELSE NULL
  END;
  SELECT role INTO actual_role FROM public.users WHERE id = NEW.user_id;
  IF actual_role IS DISTINCT FROM expected_role THEN
    RAISE EXCEPTION 'Role profile table does not match users.role';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_validate_student_profile ON public.student_profiles;
CREATE TRIGGER trg_validate_student_profile BEFORE INSERT OR UPDATE ON public.student_profiles
  FOR EACH ROW EXECUTE FUNCTION public.validate_role_profile();
DROP TRIGGER IF EXISTS trg_validate_teacher_profile ON public.teacher_profiles;
CREATE TRIGGER trg_validate_teacher_profile BEFORE INSERT OR UPDATE ON public.teacher_profiles
  FOR EACH ROW EXECUTE FUNCTION public.validate_role_profile();
DROP TRIGGER IF EXISTS trg_validate_parent_profile ON public.parent_profiles;
CREATE TRIGGER trg_validate_parent_profile BEFORE INSERT OR UPDATE ON public.parent_profiles
  FOR EACH ROW EXECUTE FUNCTION public.validate_role_profile();
DROP TRIGGER IF EXISTS trg_validate_admin_profile ON public.admin_profiles;
CREATE TRIGGER trg_validate_admin_profile BEFORE INSERT OR UPDATE ON public.admin_profiles
  FOR EACH ROW EXECUTE FUNCTION public.validate_role_profile();

CREATE OR REPLACE FUNCTION public.require_user_role_profile()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
  has_profile boolean;
BEGIN
  CASE NEW.role
    WHEN 'Student' THEN SELECT EXISTS(SELECT 1 FROM public.student_profiles WHERE user_id = NEW.id) INTO has_profile;
    WHEN 'Teacher' THEN SELECT EXISTS(SELECT 1 FROM public.teacher_profiles WHERE user_id = NEW.id) INTO has_profile;
    WHEN 'Parent' THEN SELECT EXISTS(SELECT 1 FROM public.parent_profiles WHERE user_id = NEW.id) INTO has_profile;
    WHEN 'Admin' THEN SELECT EXISTS(SELECT 1 FROM public.admin_profiles WHERE user_id = NEW.id) INTO has_profile;
  END CASE;
  IF NOT COALESCE(has_profile, false) THEN
    RAISE EXCEPTION 'A matching role-specific profile is required';
  END IF;
  RETURN NULL;
END;
$$;
DROP TRIGGER IF EXISTS trg_require_user_role_profile ON public.users;
CREATE CONSTRAINT TRIGGER trg_require_user_role_profile
  AFTER INSERT OR UPDATE OF role ON public.users
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION public.require_user_role_profile();

CREATE TABLE IF NOT EXISTS public.parent_student_links (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  student_user_id uuid REFERENCES public.users(id) ON DELETE CASCADE,
  student_username text NOT NULL,
  parent_id_code text NOT NULL,
  status text NOT NULL DEFAULT 'Pending'
    CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (student_user_id IS NULL OR parent_user_id <> student_user_id),
  UNIQUE (parent_user_id, student_user_id)
);
ALTER TABLE public.parent_student_links
  ALTER COLUMN student_user_id DROP NOT NULL,
  ADD COLUMN IF NOT EXISTS student_username text,
  ADD COLUMN IF NOT EXISTS parent_id_code text;
UPDATE public.parent_student_links AS link
SET student_username = student.username,
    parent_id_code = COALESCE(
      link.parent_id_code,
      (SELECT parent.parent_id_code FROM public.users AS parent WHERE parent.id = link.parent_user_id),
      (SELECT profile.parent_id FROM public.parent_profiles AS profile WHERE profile.user_id = link.parent_user_id),
      'UNKNOWN'
    )
FROM public.users AS student
WHERE student.id = link.student_user_id
  AND (link.student_username IS NULL OR link.parent_id_code IS NULL);
ALTER TABLE public.parent_student_links
  ALTER COLUMN student_username SET NOT NULL,
  ALTER COLUMN parent_id_code SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_parent_student_pending_username
  ON public.parent_student_links (parent_user_id, lower(student_username))
  WHERE student_user_id IS NULL;
CREATE INDEX IF NOT EXISTS idx_parent_student_parent_status
  ON public.parent_student_links (parent_user_id, status);
CREATE INDEX IF NOT EXISTS idx_parent_student_student_status
  ON public.parent_student_links (student_user_id, status);

CREATE OR REPLACE FUNCTION public.validate_parent_student_link()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
  parent_role text;
  student_role text;
  parent_school text;
  student_school text;
  student_grade_section text;
BEGIN
  SELECT role, school INTO parent_role, parent_school
    FROM public.users WHERE id = NEW.parent_user_id;
  IF NEW.student_user_id IS NULL THEN
    IF parent_role IS DISTINCT FROM 'Parent'
       OR NEW.status <> 'Pending'
       OR length(btrim(NEW.student_username)) = 0 THEN
      RAISE EXCEPTION 'Unresolved parent links must remain pending and include a username';
    END IF;
    RETURN NEW;
  END IF;
  SELECT u.role, u.school, p.grade_section
    INTO student_role, student_school, student_grade_section
    FROM public.users u
    LEFT JOIN public.student_profiles p ON p.user_id = u.id
    WHERE u.id = NEW.student_user_id;
  IF parent_role IS DISTINCT FROM 'Parent' OR student_role IS DISTINCT FROM 'Student' THEN
    RAISE EXCEPTION 'A link must connect a Parent to a Student';
  END IF;
  IF parent_school IS DISTINCT FROM student_school THEN
    RAISE EXCEPTION 'Parent and Student must belong to the same school';
  END IF;
  IF student_grade_section IS NULL OR student_grade_section !~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$' THEN
    RAISE EXCEPTION 'Parent links are limited to Grade 8 students';
  END IF;
  IF NEW.student_username IS DISTINCT FROM (SELECT username FROM public.users WHERE id = NEW.student_user_id) THEN
    RAISE EXCEPTION 'Parent link username does not match the linked student';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS trg_validate_parent_student_link ON public.parent_student_links;
CREATE TRIGGER trg_validate_parent_student_link
  BEFORE INSERT OR UPDATE OF parent_user_id, student_user_id
  ON public.parent_student_links
  FOR EACH ROW EXECUTE FUNCTION public.validate_parent_student_link();

-- A completed response is committed atomically with the profile/link records.
-- The fingerprint is HMACed in the API and contains no plaintext credentials.
CREATE TABLE IF NOT EXISTS public.registration_idempotency (
  idempotency_key text PRIMARY KEY CHECK (length(idempotency_key) BETWEEN 8 AND 128),
  request_fingerprint text NOT NULL CHECK (request_fingerprint ~ '^[0-9a-f]{64}$'),
  firebase_uid text NOT NULL UNIQUE REFERENCES public.users(firebase_uid) ON DELETE CASCADE,
  response jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_registration_idempotency_created_at
  ON public.registration_idempotency (created_at);

DROP FUNCTION IF EXISTS public.complete_registration(
  text, text, text, text, text, text, text, text, text, text, text
);
CREATE OR REPLACE FUNCTION public.complete_registration(
  p_idempotency_key text,
  p_request_fingerprint text,
  p_firebase_uid text,
  p_role text,
  p_full_name text,
  p_username text,
  p_email text,
  p_school text,
  p_grade_section text,
  p_gender text,
  p_proof_reference text,
  p_parent_id text,
  p_security_question text,
  p_security_answer_hash text,
  p_linked_student_username text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  previous_fingerprint text;
  previous_response jsonb;
  new_user_id uuid;
  linked_student_id uuid;
  matched_parent boolean := false;
  parent_status text := 'Pending';
  registration_response jsonb;
BEGIN
  IF p_idempotency_key IS NULL OR length(p_idempotency_key) NOT BETWEEN 8 AND 128
     OR p_request_fingerprint IS NULL OR p_request_fingerprint !~ '^[0-9a-f]{64}$'
     OR p_firebase_uid IS NULL
     OR p_role IS NULL OR p_role NOT IN ('Student', 'Parent')
     OR p_email IS NULL OR p_email <> lower(p_email)
     OR p_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
     OR p_school IS DISTINCT FROM 'MAU Community School' THEN
    RAISE EXCEPTION 'Invalid registration parameters';
  END IF;

  SELECT request_fingerprint, response
    INTO previous_fingerprint, previous_response
    FROM public.registration_idempotency
    WHERE idempotency_key = p_idempotency_key;
  IF FOUND THEN
    IF previous_fingerprint <> p_request_fingerprint THEN
      RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'IDEMPOTENCY_KEY_REUSED';
    END IF;
    RETURN previous_response;
  END IF;

  IF p_role = 'Student' AND (
    p_grade_section IS NULL OR length(btrim(p_grade_section)) = 0
    OR p_gender IS NULL
    OR p_gender NOT IN ('Female', 'Male', 'Other', 'Prefer not to say')
    OR p_proof_reference IS NULL OR length(btrim(p_proof_reference)) NOT BETWEEN 1 AND 255
  ) THEN
    RAISE EXCEPTION 'Student gradeSection, gender, and proof reference are required';
  END IF;
  IF p_role = 'Parent' AND (
    p_linked_student_username IS NULL OR p_grade_section IS NOT NULL
    OR (p_parent_id IS NOT NULL AND length(btrim(p_parent_id)) NOT BETWEEN 1 AND 80)
  ) THEN
    RAISE EXCEPTION 'Parent requires a linked student username; Parent ID is optional';
  END IF;

  IF p_role = 'Parent' THEN
    SELECT u.id,
           u.status = 'Active'
             AND profile.parent_id IS NOT NULL
             AND lower(profile.parent_id) = lower(p_parent_id)
      INTO linked_student_id, matched_parent
      FROM public.users AS u
      JOIN public.student_profiles AS profile ON profile.user_id = u.id
      WHERE u.username = lower(p_linked_student_username)
        AND u.role = 'Student'
        AND u.school = p_school
        AND profile.grade_section ~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$';
    IF COALESCE(matched_parent, false) THEN parent_status := 'Active'; END IF;
  END IF;

  INSERT INTO public.users(
    firebase_uid, role, full_name, username, email, school, status,
    security_question, security_answer_hash, parent_id_code
  ) VALUES (
    p_firebase_uid, p_role, p_full_name, lower(p_username), lower(p_email), p_school, parent_status,
    p_security_question, p_security_answer_hash,
    CASE WHEN p_role = 'Parent' THEN btrim(p_parent_id) ELSE NULL END
  ) RETURNING id INTO new_user_id;

  IF p_role = 'Student' THEN
    INSERT INTO public.student_profiles(
      user_id, grade_section, gender, proof_reference, parent_id
    ) VALUES (
      new_user_id, p_grade_section, p_gender, btrim(p_proof_reference), NULLIF(btrim(p_parent_id), '')
    );
  ELSE
    INSERT INTO public.parent_profiles(user_id, parent_id)
      VALUES (new_user_id, btrim(p_parent_id));
    INSERT INTO public.parent_student_links(
      parent_user_id, student_user_id, student_username, parent_id_code, status
    ) VALUES (
      new_user_id,
      linked_student_id,
      lower(p_linked_student_username),
      COALESCE(NULLIF(btrim(p_parent_id), ''), 'UNKNOWN'),
      parent_status
    );
  END IF;

  registration_response := jsonb_build_object(
    'registrationId', new_user_id,
    'username', lower(p_username),
    'role', p_role,
    'status', parent_status,
    'school', p_school
  );
  INSERT INTO public.registration_idempotency(
    idempotency_key, request_fingerprint, firebase_uid, response
  ) VALUES (
    p_idempotency_key, p_request_fingerprint, p_firebase_uid, registration_response
  );
  RETURN registration_response;
END;
$$;

CREATE TABLE IF NOT EXISTS public.auth_rate_limits (
  action text NOT NULL,
  subject_hash text NOT NULL,
  window_start timestamptz NOT NULL,
  hit_count integer NOT NULL CHECK (hit_count > 0),
  PRIMARY KEY (action, subject_hash, window_start)
);
CREATE INDEX IF NOT EXISTS idx_auth_rate_limits_window ON public.auth_rate_limits(window_start);

CREATE OR REPLACE FUNCTION public.consume_auth_rate_limit(
  p_action text, p_subject_hash text, p_limit integer, p_window_seconds integer
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_window_start timestamptz;
  v_allowed boolean;
BEGIN
  IF p_action IS NULL OR length(p_action) > 64
     OR p_subject_hash IS NULL OR length(p_subject_hash) <> 64
     OR p_limit < 1 OR p_limit > 10000
     OR p_window_seconds < 1 OR p_window_seconds > 86400 THEN
    RAISE EXCEPTION 'Invalid rate-limit arguments';
  END IF;
  v_window_start := to_timestamp(
    floor(extract(epoch FROM clock_timestamp()) / p_window_seconds) * p_window_seconds
  );
  INSERT INTO public.auth_rate_limits(action, subject_hash, window_start, hit_count)
  VALUES (p_action, p_subject_hash, v_window_start, 1)
  ON CONFLICT (action, subject_hash, window_start)
  DO UPDATE SET hit_count = public.auth_rate_limits.hit_count + 1
    WHERE public.auth_rate_limits.hit_count < p_limit
  RETURNING true INTO v_allowed;
  RETURN COALESCE(v_allowed, false);
END;
$$;

CREATE OR REPLACE FUNCTION public.prune_auth_rate_limits()
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE removed bigint;
BEGIN
  DELETE FROM public.auth_rate_limits WHERE window_start < now() - interval '2 days';
  GET DIAGNOSTICS removed = ROW_COUNT;
  RETURN removed;
END;
$$;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teacher_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.parent_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.parent_student_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.registration_idempotency ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.auth_rate_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.users, public.student_profiles, public.teacher_profiles,
  public.parent_profiles, public.admin_profiles, public.parent_student_links,
  public.registration_idempotency, public.auth_rate_limits FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.users, public.student_profiles,
  public.teacher_profiles, public.parent_profiles, public.admin_profiles,
  public.parent_student_links, public.registration_idempotency, public.auth_rate_limits
  TO service_role;
REVOKE ALL ON FUNCTION public.complete_registration(
  text, text, text, text, text, text, text, text, text, text, text, text, text, text, text
) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.complete_registration(
  text, text, text, text, text, text, text, text, text, text, text, text, text, text, text
) TO service_role;
REVOKE ALL ON FUNCTION public.consume_auth_rate_limit(text, text, integer, integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.consume_auth_rate_limit(text, text, integer, integer)
  TO service_role;
REVOKE ALL ON FUNCTION public.prune_auth_rate_limits() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prune_auth_rate_limits() TO service_role;
