ALTER TABLE public.parent_profiles
  ADD COLUMN IF NOT EXISTS relation text NOT NULL DEFAULT 'Guardian'
    CHECK (length(btrim(relation)) BETWEEN 1 AND 80);

CREATE OR REPLACE FUNCTION public.update_parent_profile(
  p_user_id uuid,
  p_full_name text,
  p_relation text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF length(btrim(p_full_name)) NOT BETWEEN 1 AND 120 OR
     length(btrim(p_relation)) NOT BETWEEN 1 AND 80 THEN
    RAISE EXCEPTION 'Invalid parent profile values';
  END IF;
  UPDATE public.users
    SET full_name = btrim(p_full_name), updated_at = now()
    WHERE id = p_user_id AND role = 'Parent' AND status = 'Active';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active parent profile not found';
  END IF;
  UPDATE public.parent_profiles
    SET relation = btrim(p_relation), updated_at = now()
    WHERE user_id = p_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Parent profile not found';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_parent_security_question(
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
    RAISE EXCEPTION 'Invalid parent security question values';
  END IF;
  UPDATE public.users
    SET security_question = btrim(p_security_question),
        security_answer_hash = p_security_answer_hash,
        updated_at = now()
    WHERE id = p_user_id AND role = 'Parent' AND status = 'Active';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active parent profile not found';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.update_parent_profile(uuid, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.update_parent_security_question(uuid, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_parent_profile(uuid, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.update_parent_security_question(uuid, text, text) TO service_role;
