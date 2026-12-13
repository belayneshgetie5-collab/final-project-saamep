-- Run after the demo users and Grade 8 student profiles have been seeded.
-- The insert is a no-op unless both demo accounts are active in the same school.
INSERT INTO public.parent_student_links (
  parent_user_id,
  student_user_id,
  student_username,
  parent_id_code,
  status
)
SELECT parent.id,
       student.id,
       student.username,
       COALESCE(parent.parent_id_code, parent_profile.parent_id, 'MAU-PARENT-DEMO'),
       'Active'
FROM public.users AS parent
JOIN public.parent_profiles AS parent_profile ON parent_profile.user_id = parent.id
JOIN public.users AS student
  ON student.username = 'seble'
 AND student.role = 'Student'
JOIN public.student_profiles AS student_profile ON student_profile.user_id = student.id
WHERE parent.username = 'parent_mengstu'
  AND parent.role = 'Parent'
  AND parent.status = 'Active'
  AND student.status = 'Active'
  AND parent.school = 'MAU Community School'
  AND student.school = parent.school
  AND student_profile.grade_section ~* '^(grade|year)[[:space:]]*8([[:space:]]*([/, -][[:space:]]*)?(section[[:space:]]*)?[a-z0-9]+)?$'
ON CONFLICT (parent_user_id, student_user_id)
DO UPDATE SET
  student_username = EXCLUDED.student_username,
  parent_id_code = EXCLUDED.parent_id_code,
  status = 'Active',
  updated_at = now();
