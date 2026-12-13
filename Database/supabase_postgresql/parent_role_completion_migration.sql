-- Apply after auth_and_users_schema.sql and the existing security migrations.
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS parent_id_code text,
  ADD COLUMN IF NOT EXISTS preferred_language text NOT NULL DEFAULT 'en';

ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_status_check;
ALTER TABLE public.users
  ADD CONSTRAINT users_status_check
  CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected'));

ALTER TABLE public.parent_student_links
  DROP CONSTRAINT IF EXISTS parent_student_links_status_check;
ALTER TABLE public.parent_student_links
  ADD CONSTRAINT parent_student_links_status_check
  CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected'));

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'users_preferred_language_check'
      AND conrelid = 'public.users'::regclass
  ) THEN
    ALTER TABLE public.users
      ADD CONSTRAINT users_preferred_language_check
      CHECK (preferred_language IN ('en', 'am'));
  END IF;
END;
$$;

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
  actual_student_username text;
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
  SELECT u.role, u.school, p.grade_section, u.username
    INTO student_role, student_school, student_grade_section, actual_student_username
    FROM public.users AS u
    LEFT JOIN public.student_profiles AS p ON p.user_id = u.id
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
  IF NEW.student_username IS DISTINCT FROM actual_student_username THEN
    RAISE EXCEPTION 'Parent link username does not match the linked student';
  END IF;
  RETURN NEW;
END;
$$;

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
  account_status text := 'Pending';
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
    p_linked_student_username IS NULL
    OR length(btrim(p_linked_student_username)) NOT BETWEEN 3 AND 32
    OR p_grade_section IS NOT NULL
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
    IF COALESCE(matched_parent, false) THEN account_status := 'Active'; END IF;
  END IF;

  INSERT INTO public.users(
    firebase_uid, role, full_name, username, email, school, status,
    security_question, security_answer_hash, parent_id_code
  ) VALUES (
    p_firebase_uid, p_role, p_full_name, lower(p_username), lower(p_email), p_school, account_status,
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
      account_status
    );
  END IF;

  registration_response := jsonb_build_object(
    'registrationId', new_user_id,
    'username', lower(p_username),
    'role', p_role,
    'status', account_status,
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

CREATE OR REPLACE FUNCTION public.admin_create_parent_student_link(
  p_parent_user_id uuid,
  p_student_user_id uuid
)
RETURNS SETOF public.parent_student_links
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  link_id uuid;
  v_student_username text;
  v_parent_id_code text;
BEGIN
  SELECT student.username, parent.parent_id_code
    INTO v_student_username, v_parent_id_code
    FROM public.users AS parent
    JOIN public.users AS student ON student.id = p_student_user_id
    JOIN public.student_profiles AS profile ON profile.user_id = student.id
    WHERE parent.id = p_parent_user_id
      AND parent.role = 'Parent'
      AND student.role = 'Student'
      AND parent.school = student.school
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
  VALUES (
    p_parent_user_id,
    p_student_user_id,
    v_student_username,
    COALESCE(v_parent_id_code, 'UNKNOWN'),
    'Pending'
  )
  ON CONFLICT (parent_user_id, student_user_id)
  DO UPDATE SET
    status = CASE WHEN existing.status = 'Active' THEN existing.status ELSE 'Pending' END,
    updated_at = now()
  RETURNING id INTO link_id;
  RETURN QUERY SELECT * FROM public.parent_student_links WHERE id = link_id;
END;
$$;
