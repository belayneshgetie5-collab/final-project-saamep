ALTER TABLE public.teacher_profiles
  ADD COLUMN IF NOT EXISTS specialization text;

ALTER TABLE public.teacher_profiles
  DROP CONSTRAINT IF EXISTS teacher_profiles_specialization_check;

ALTER TABLE public.teacher_profiles
  ADD CONSTRAINT teacher_profiles_specialization_check
  CHECK (specialization IS NULL OR specialization IN (
    'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
    'Citizenship', 'አማርኛ'
  ));

CREATE OR REPLACE FUNCTION public.update_teacher_profile(
  p_user_id uuid,
  p_full_name text,
  p_specialization text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF length(btrim(p_full_name)) NOT BETWEEN 1 AND 120 OR
     p_specialization NOT IN (
       'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
       'Citizenship', 'አማርኛ'
     ) THEN
    RAISE EXCEPTION 'Invalid teacher profile data';
  END IF;

  UPDATE public.users
  SET full_name = btrim(p_full_name), updated_at = now()
  WHERE id = p_user_id AND role = 'Teacher' AND status = 'Active';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active teacher profile not found';
  END IF;

  INSERT INTO public.teacher_profiles(user_id, specialization)
  VALUES (p_user_id, p_specialization)
  ON CONFLICT (user_id) DO UPDATE
    SET specialization = EXCLUDED.specialization, updated_at = now();
END;
$$;

CREATE OR REPLACE FUNCTION public.update_teacher_security_question(
  p_user_id uuid,
  p_security_question text,
  p_security_answer_hash text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF length(btrim(p_security_question)) NOT BETWEEN 1 AND 200 OR
     length(p_security_answer_hash) < 20 THEN
    RAISE EXCEPTION 'Invalid security recovery data';
  END IF;

  UPDATE public.users
  SET security_question = btrim(p_security_question),
      security_answer_hash = p_security_answer_hash,
      updated_at = now()
  WHERE id = p_user_id AND role = 'Teacher' AND status = 'Active';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active teacher profile not found';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.update_teacher_profile(uuid, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.update_teacher_security_question(uuid, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_teacher_profile(uuid, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.update_teacher_security_question(uuid, text, text) TO service_role;
