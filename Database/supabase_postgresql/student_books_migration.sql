-- Structured, grade-scoped books and per-student reading progress.
-- Apply after learning_module_migration.sql.
ALTER TABLE public.learning_materials
  ADD COLUMN IF NOT EXISTS chapter_id text,
  ADD COLUMN IF NOT EXISTS grade_level smallint,
  ADD COLUMN IF NOT EXISTS author_or_source text,
  ADD COLUMN IF NOT EXISTS material_type text,
  ADD COLUMN IF NOT EXISTS file_format text,
  ADD COLUMN IF NOT EXISTS content_json jsonb,
  ADD COLUMN IF NOT EXISTS file_size_label text,
  ADD COLUMN IF NOT EXISTS is_published boolean NOT NULL DEFAULT true;

UPDATE public.learning_materials
SET grade_level = NULLIF(substring(grade from '[0-9]+'), '')::smallint
WHERE grade_level IS NULL
  AND grade ~ '^[[:space:]]*(Grade|Year)[[:space:]]+8([[:space:]]|$)';

UPDATE public.learning_materials
SET material_type = CASE
      WHEN type = 'Textbook' THEN 'textbook'
      WHEN book_category = 'recommendation' OR type = 'Reference Book' THEN 'recommendation'
      WHEN type = 'PDF Notes' THEN 'pdf_note'
      ELSE 'word_note'
    END,
    file_format = CASE
      WHEN lower(coalesce(file_name, file_path, '')) LIKE '%.pdf' OR type = 'PDF Notes'
        THEN 'pdf'
      WHEN lower(coalesce(file_name, file_path, '')) LIKE '%.docx' THEN 'docx'
      ELSE 'text'
    END,
    author_or_source = coalesce(author_or_source, 'MAU Community School'),
    file_size_label = coalesce(file_size_label,
      CASE WHEN file_size IS NULL THEN 'Available in app'
           ELSE pg_size_pretty(file_size) END)
WHERE material_type IS NULL OR file_format IS NULL OR author_or_source IS NULL
   OR file_size_label IS NULL;

ALTER TABLE public.learning_materials
  DROP CONSTRAINT IF EXISTS learning_materials_grade_level_check,
  DROP CONSTRAINT IF EXISTS learning_materials_material_type_check,
  DROP CONSTRAINT IF EXISTS learning_materials_file_format_check;
ALTER TABLE public.learning_materials
  ADD CONSTRAINT learning_materials_grade_level_check
    CHECK (grade_level IS NULL OR grade_level = 8),
  ADD CONSTRAINT learning_materials_material_type_check
    CHECK (material_type IS NULL OR material_type IN ('textbook', 'recommendation', 'pdf_note', 'word_note')),
  ADD CONSTRAINT learning_materials_file_format_check
    CHECK (file_format IS NULL OR file_format IN ('pdf', 'docx', 'text'));
CREATE INDEX IF NOT EXISTS idx_learning_materials_published_books
  ON public.learning_materials(course_id, grade_level, material_type)
  WHERE is_published = true;

CREATE TABLE IF NOT EXISTS public.student_material_progress (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  material_id uuid NOT NULL REFERENCES public.learning_materials(material_id) ON DELETE CASCADE,
  last_chapter_index integer NOT NULL DEFAULT 0 CHECK (last_chapter_index >= 0),
  progress_percent numeric(5, 2) NOT NULL DEFAULT 0
    CHECK (progress_percent >= 0 AND progress_percent <= 100),
  is_completed boolean NOT NULL DEFAULT false,
  last_read_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT student_material_progress_student_material_key UNIQUE (student_id, material_id)
);
CREATE INDEX IF NOT EXISTS idx_student_material_progress_student
  ON public.student_material_progress(student_id, last_read_at DESC);

ALTER TABLE public.learning_materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_material_progress ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.learning_materials TO authenticated;
REVOKE ALL ON public.student_material_progress FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.student_material_progress TO authenticated;

-- Supabase-authenticated clients may use a Firebase UID claim when configured
-- with the project's external JWT provider. The API remains the normal access
-- path and uses its own role/grade checks with the service role.
CREATE OR REPLACE FUNCTION public.current_mau_student_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT u.id
  FROM public.users AS u
  WHERE u.firebase_uid = coalesce(auth.jwt() ->> 'firebase_uid', auth.jwt() ->> 'sub')
    AND u.role = 'Student'
    AND u.status = 'Active'
  LIMIT 1
$$;
REVOKE ALL ON FUNCTION public.current_mau_student_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_mau_student_id() TO authenticated;
CREATE OR REPLACE FUNCTION public.current_mau_student_grade()
RETURNS smallint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT NULLIF(substring(u.grade_section from '[0-9]+'), '')::smallint
  FROM public.users AS u
  WHERE u.id = public.current_mau_student_id()
  LIMIT 1
$$;
REVOKE ALL ON FUNCTION public.current_mau_student_grade() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_mau_student_grade() TO authenticated;

DROP POLICY IF EXISTS student_books_published_grade_read ON public.learning_materials;
CREATE POLICY student_books_published_grade_read
  ON public.learning_materials FOR SELECT TO authenticated
  USING (
    is_published = true
    AND grade_level = public.current_mau_student_grade()
  );
DROP POLICY IF EXISTS student_material_progress_own_read ON public.student_material_progress;
CREATE POLICY student_material_progress_own_read
  ON public.student_material_progress FOR SELECT TO authenticated
  USING (
    student_id = public.current_mau_student_id()
    AND EXISTS (
      SELECT 1 FROM public.learning_materials AS material
      WHERE material.material_id = student_material_progress.material_id
        AND material.is_published = true
        AND material.grade_level = public.current_mau_student_grade()
    )
  );
DROP POLICY IF EXISTS student_material_progress_own_insert ON public.student_material_progress;
CREATE POLICY student_material_progress_own_insert
  ON public.student_material_progress FOR INSERT TO authenticated
  WITH CHECK (
    student_id = public.current_mau_student_id()
    AND EXISTS (
      SELECT 1 FROM public.learning_materials AS material
      WHERE material.material_id = student_material_progress.material_id
        AND material.is_published = true
        AND material.grade_level = public.current_mau_student_grade()
    )
  );
DROP POLICY IF EXISTS student_material_progress_own_update ON public.student_material_progress;
CREATE POLICY student_material_progress_own_update
  ON public.student_material_progress FOR UPDATE TO authenticated
  USING (
    student_id = public.current_mau_student_id()
    AND EXISTS (
      SELECT 1 FROM public.learning_materials AS material
      WHERE material.material_id = student_material_progress.material_id
        AND material.is_published = true
        AND material.grade_level = public.current_mau_student_grade()
    )
  )
  WITH CHECK (
    student_id = public.current_mau_student_id()
    AND EXISTS (
      SELECT 1 FROM public.learning_materials AS material
      WHERE material.material_id = student_material_progress.material_id
        AND material.is_published = true
        AND material.grade_level = public.current_mau_student_grade()
    )
  );

WITH subjects(subject, slug) AS (
  VALUES
    ('Mathematics', 'mathematics'),
    ('English', 'english'),
    ('General Science', 'general-science'),
    ('ሕብረተሰብ', 'social-studies'),
    ('Citizenship', 'citizenship'),
    ('አማርኛ', 'amharic')
),
lessons AS (
  SELECT subject,
    CASE subject
      WHEN 'Mathematics' THEN 'Number, shape, and measurement ideas build through clear steps.'
      WHEN 'English' THEN 'Reading, speaking, and writing improve through evidence and practice.'
      WHEN 'General Science' THEN 'Scientific ideas are explored through observation and fair tests.'
      WHEN 'ሕብረተሰብ' THEN 'ማህበረሰብን፣ ታሪክን እና አካባቢን በማስረጃ እንመረምራለን።'
      WHEN 'Citizenship' THEN 'Rights, responsibilities, and participation strengthen a fair community.'
      ELSE 'አማርኛን በማንበብ፣ በመጻፍ እና በሰዋሰው እናዳብራለን።'
    END AS idea,
    CASE subject
      WHEN 'Mathematics' THEN 'For 3/4 + 1/8, rewrite 3/4 as 6/8; the sum is 7/8.'
      WHEN 'English' THEN 'A paragraph about shade trees may have the main idea: trees make the schoolyard healthier.'
      WHEN 'General Science' THEN 'Change one factor, such as light, while keeping water and seed type the same.'
      WHEN 'ሕብረተሰብ' THEN 'የአካባቢ ካርታ ቦታዎችን በምልክት ያሳያል፤ ምሳሌ፦ ትምህርት ቤትና ወንዝ።'
      WHEN 'Citizenship' THEN 'A class election respects participation when every learner can vote freely.'
      ELSE 'ምሳሌ፦ “ተማሪው መጽሐፉን አነበበ።” ውስጥ “ተማሪው” የዓረፍተ ነገሩ ባለቤት ነው።'
    END AS example
  FROM subjects
),
book_rows AS (
  SELECT
    subjects.subject,
    subjects.slug,
    subjects.subject AS course_id,
    grade.grade_level,
    grade.grade_label,
    kind.material_type,
    kind.legacy_type,
    kind.book_category,
    kind.title_suffix,
    lessons.idea,
    lessons.example,
    CASE WHEN kind.material_type = 'pdf_note' THEN 'pdf' ELSE 'text' END AS file_format
  FROM subjects
  JOIN lessons USING (subject)
  CROSS JOIN (VALUES (8, 'Grade 8')) AS grade(grade_level, grade_label)
  CROSS JOIN (VALUES
    ('textbook', 'Textbook', 'textbook', 'Student Textbook'),
    ('recommendation', 'Reference Book', 'recommendation', 'Recommended Reading'),
    ('pdf_note', 'PDF Notes', 'notes', 'Study Notes')
  ) AS kind(material_type, legacy_type, book_category, title_suffix)
)
INSERT INTO public.learning_materials (
  material_id, course_id, chapter_id, grade_level, title, author_or_source,
  material_type, file_format, content_json, file_size_label, is_published,
  type, subject, grade, chapter, content, book_category, source_type,
  teacher_id, created_by
)
SELECT
  md5('mau-books:' || row.grade_level || ':' || row.subject || ':' || row.material_type)::uuid,
  row.course_id,
  NULL,
  row.grade_level,
  row.grade_label || ' ' || row.subject || ' ' || row.title_suffix,
  'MAU Community School Curriculum Team',
  row.material_type,
  row.file_format,
  jsonb_build_object(
    'chapters', jsonb_build_array(
      jsonb_build_object(
        'title', 'Chapter 1: Foundations',
        'sections', jsonb_build_array(jsonb_build_object(
          'heading', 'Core idea',
          'body', row.idea,
          'key_points', jsonb_build_array(row.idea, 'Use evidence and explain each step.'),
          'examples', jsonb_build_array(row.example)
        ))
      ),
      jsonb_build_object(
        'title', 'Chapter 2: Practice and application',
        'sections', jsonb_build_array(jsonb_build_object(
          'heading', 'Worked example',
          'body', row.example,
          'key_points', jsonb_build_array('Read the question carefully.', 'Connect the example to a real situation.'),
          'examples', jsonb_build_array(row.example)
        ))
      ),
      jsonb_build_object(
        'title', 'Chapter 3: Review and reflection',
        'sections', jsonb_build_array(jsonb_build_object(
          'heading', 'Key takeaways',
          'body', 'Explain the main idea in your own words, then practise with a new example.',
          'key_points', jsonb_build_array('Define important terms.', 'Check your reasoning.', 'Share a respectful conclusion.'),
          'examples', jsonb_build_array(row.example)
        ))
      )
    )
  ),
  CASE WHEN row.file_format = 'pdf' THEN 'In-app PDF notes' ELSE 'Available in app' END,
  true,
  row.legacy_type,
  row.subject,
  row.grade_label,
  'Chapters 1-3',
  row.idea || E'\n\n' || row.example,
  row.book_category,
  'upload',
  author.id,
  author.id
FROM book_rows AS row
CROSS JOIN LATERAL (
  SELECT id FROM public.users
  WHERE role IN ('Teacher', 'Admin') AND status = 'Active'
  ORDER BY CASE WHEN role = 'Admin' THEN 0 ELSE 1 END, created_at
  LIMIT 1
) AS author
ON CONFLICT (material_id) DO UPDATE SET
  course_id = EXCLUDED.course_id,
  grade_level = EXCLUDED.grade_level,
  title = EXCLUDED.title,
  author_or_source = EXCLUDED.author_or_source,
  material_type = EXCLUDED.material_type,
  file_format = EXCLUDED.file_format,
  content_json = EXCLUDED.content_json,
  file_size_label = EXCLUDED.file_size_label,
  is_published = true,
  content = EXCLUDED.content,
  book_category = EXCLUDED.book_category,
  updated_at = now();
