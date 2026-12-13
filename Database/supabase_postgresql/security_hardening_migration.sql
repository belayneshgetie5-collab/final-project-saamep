-- Apply as the Supabase project owner. Existing non-Grade-8 rows are preserved
-- for administrative review, but new or modified profile rows must be Grade 8.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.student_profiles'::regclass
      AND conname = 'student_profiles_grade8_check'
  ) THEN
    ALTER TABLE public.student_profiles
      ADD CONSTRAINT student_profiles_grade8_check
      CHECK (
        grade_section ~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$'
      ) NOT VALID;
  END IF;
END;
$$;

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
  RETURN NEW;
END;
$$;
