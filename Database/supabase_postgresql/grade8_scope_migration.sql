-- Restrict all new learning records to the supported MAU curriculum.
ALTER TABLE public.courses
  DROP CONSTRAINT IF EXISTS courses_grade_scope_check,
  DROP CONSTRAINT IF EXISTS courses_subject_scope_check;
ALTER TABLE public.courses
  ADD CONSTRAINT courses_grade_scope_check
    CHECK (grade = 'Grade 8') NOT VALID,
  ADD CONSTRAINT courses_subject_scope_check
    CHECK (course_name IN (
      'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
      'Citizenship', 'አማርኛ'
    )) NOT VALID;

ALTER TABLE public.learning_materials
  DROP CONSTRAINT IF EXISTS learning_materials_grade_scope_check,
  DROP CONSTRAINT IF EXISTS learning_materials_subject_scope_check;
ALTER TABLE public.learning_materials
  ADD CONSTRAINT learning_materials_grade_scope_check
    CHECK (grade = 'Grade 8') NOT VALID,
  ADD CONSTRAINT learning_materials_subject_scope_check
    CHECK (subject IN (
      'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
      'Citizenship', 'አማርኛ'
    )) NOT VALID;

ALTER TABLE public.videos
  DROP CONSTRAINT IF EXISTS videos_grade_scope_check;
ALTER TABLE public.videos
  ADD CONSTRAINT videos_grade_scope_check CHECK (grade = 8) NOT VALID;

ALTER TABLE public.learning_questions
  DROP CONSTRAINT IF EXISTS learning_questions_grade_scope_check,
  DROP CONSTRAINT IF EXISTS learning_questions_subject_scope_check;
ALTER TABLE public.learning_questions
  ADD CONSTRAINT learning_questions_grade_scope_check
    CHECK (grade = 'Grade 8') NOT VALID,
  ADD CONSTRAINT learning_questions_subject_scope_check
    CHECK (subject IN (
      'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
      'Citizenship', 'አማርኛ'
    )) NOT VALID;

ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_grade_scope_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_grade_scope_check CHECK (grade = 8) NOT VALID;

ALTER TABLE public.study_plans
  DROP CONSTRAINT IF EXISTS study_plans_grade_scope_check;
ALTER TABLE public.study_plans
  ADD CONSTRAINT study_plans_grade_scope_check
    CHECK (grade IS NULL OR grade = 8) NOT VALID;

ALTER TABLE public.student_scores
  DROP CONSTRAINT IF EXISTS student_scores_subject_scope_check;
ALTER TABLE public.student_scores
  ADD CONSTRAINT student_scores_subject_scope_check
    CHECK (subject IN (
      'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
      'Citizenship', 'አማርኛ'
    )) NOT VALID;
