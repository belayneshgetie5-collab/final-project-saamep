-- Idempotent Grade 8 curriculum assessment seed. Apply after learning_module_migration.sql and bilingual_language_migration.sql.
ALTER TABLE public.quizzes
  ADD COLUMN IF NOT EXISTS difficulty text NOT NULL DEFAULT 'Standard';
ALTER TABLE public.quizzes
  DROP CONSTRAINT IF EXISTS quizzes_difficulty_check;
ALTER TABLE public.quizzes
  ADD CONSTRAINT quizzes_difficulty_check
  CHECK (difficulty IN ('Foundational', 'Standard', 'Advanced'));

ALTER TABLE public.videos
  ADD COLUMN IF NOT EXISTS is_published boolean NOT NULL DEFAULT true;

WITH lesson_seed(
  course_id, grade, lesson_number, chapter, chapter_am, title, title_am, video_id,
  video_url, duration_seconds
) AS (
  VALUES
    ('Mathematics', 8, 1, 'Unit 1: Rational numbers', 'ምዕራፍ 1፡ ምክንያታዊ ቁጥሮች', 'Grade 8 Mathematics: Rational Numbers', '8ኛ ክፍል ሒሳብ፡ ምክንያታዊ ቁጥሮች', 'QBl2LPRL9DE', 'https://www.youtube.com/watch?v=QBl2LPRL9DE', 8615),
    ('Mathematics', 8, 2, 'Unit 1: Rational numbers', 'ምዕራፍ 1፡ ምክንያታዊ ቁጥሮች', 'Grade 8 Mathematics: The Concept of Rational Numbers', '8ኛ ክፍል ሒሳብ፡ የምክንያታዊ ቁጥሮች ጽንሰ ሀሳብ', 'VIzB57Eqez4', 'https://www.youtube.com/watch?v=VIzB57Eqez4', 2151),
    ('English', 8, 1, 'Unit 1: Economic activities', 'ምዕራፍ 1፡ የኢኮኖሚ እንቅስቃሴዎች', 'English for Grade 8: Unit 1', '8ኛ ክፍል እንግሊዝኛ፡ ምዕራፍ 1', '_ot_60yeClo', 'https://www.youtube.com/watch?v=_ot_60yeClo', 2616),
    ('English', 8, 2, 'Unit 3: Reading and language', 'ምዕራፍ 3፡ ንባብና ቋንቋ', 'English for Grade 8: Unit 3 Part 1', '8ኛ ክፍል እንግሊዝኛ፡ ምዕራፍ 3 ክፍል 1', 'VHcoAeYoT4I', 'https://www.youtube.com/watch?v=VHcoAeYoT4I', 1241),
    ('General Science', 8, 1, 'Unit 1: General science', 'ምዕራፍ 1፡ አጠቃላይ ሳይንስ', 'Grade 8 General Science: Unit 1', '8ኛ ክፍል አጠቃላይ ሳይንስ፡ ምዕራፍ 1', 'qzS97cjpvkU', 'https://www.youtube.com/watch?v=qzS97cjpvkU', 2164),
    ('General Science', 8, 2, 'Unit 2: Composition of matter', 'ምዕራፍ 2፡ የቁስ አካል አወቃቀር', 'Grade 8 General Science: Composition of Matter', '8ኛ ክፍል አጠቃላይ ሳይንስ፡ የቁስ አካል አወቃቀር', 'L5xrCtabQZY', 'https://www.youtube.com/watch?v=L5xrCtabQZY', 2900),
    ('ሕብረተሰብ', 8, 1, 'Unit 1: Forces shaping Earth', 'ምዕራፍ 1፡ ምድርን የሚቀርጹ ኃይሎች', 'Grade 8 Social Studies: Forces Shaping the Earth', '8ኛ ክፍል ሕብረተሰብ፡ ምድርን የሚቀርጹ ኃይሎች', 'APsBzjh8wsQ', 'https://www.youtube.com/watch?v=APsBzjh8wsQ', 3445),
    ('ሕብረተሰብ', 8, 2, 'Unit 2: Ethiopian new curriculum', 'ምዕራፍ 2፡ አዲሱ የኢትዮጵያ ሥርዓተ ትምህርት', 'Grade 8 Social Studies: Unit 2', '8ኛ ክፍል ሕብረተሰብ፡ ምዕራፍ 2', 'lyzXljxekWQ', 'https://www.youtube.com/watch?v=lyzXljxekWQ', 1108),
    ('Citizenship', 8, 1, 'Unit 2: State and government', 'ምዕራፍ 2፡ መንግሥትና አስተዳደር', 'Grade 8 Citizenship: State and Government', '8ኛ ክፍል ዜግነት፡ መንግሥትና አስተዳደር', 'DL9goK88woU', 'https://www.youtube.com/watch?v=DL9goK88woU', 3495),
    ('Citizenship', 8, 2, 'Unit 3: Democracy', 'ምዕራፍ 3፡ ዴሞክራሲ', 'Grade 8 Citizenship: The Concept of Democracy', '8ኛ ክፍል ዜግነት፡ የዴሞክራሲ ጽንሰ ሀሳብ', 'TCsRZrOFQ9E', 'https://www.youtube.com/watch?v=TCsRZrOFQ9E', 1988),
    ('አማርኛ', 8, 1, 'ምዕራፍ 1: አማርኛ', 'ምዕራፍ 1፡ አማርኛ', '8ኛ ክፍል አማርኛ: ምዕራፍ 1', '8ኛ ክፍል አማርኛ፡ ምዕራፍ 1', 'kAbRXyxnkII', 'https://www.youtube.com/watch?v=kAbRXyxnkII', 3103),
    ('አማርኛ', 8, 2, 'ምዕራፍ 3: ቅኔ', 'ምዕራፍ 3፡ ቅኔ', '8ኛ ክፍል አማርኛ: ቅኔ እና የቅኔ አፈታት', '8ኛ ክፍል አማርኛ፡ ቅኔና የቅኔ አፈታት', 'UphXkXBdf30', 'https://www.youtube.com/watch?v=UphXkXBdf30', 805)
),
author AS (
  SELECT id
  FROM public.users
  WHERE role IN ('Teacher', 'Admin') AND status = 'Active'
  ORDER BY CASE WHEN role = 'Teacher' THEN 0 ELSE 1 END, created_at, id
  LIMIT 1
),
seeded AS (
  SELECT
    lesson.*,
    (substr(md5('mau-curated-video:' || lesson.course_id || ':' || lesson.grade || ':' || lesson.lesson_number), 1, 8) || '-' ||
     substr(md5('mau-curated-video:' || lesson.course_id || ':' || lesson.grade || ':' || lesson.lesson_number), 9, 4) || '-' ||
     substr(md5('mau-curated-video:' || lesson.course_id || ':' || lesson.grade || ':' || lesson.lesson_number), 13, 4) || '-' ||
     substr(md5('mau-curated-video:' || lesson.course_id || ':' || lesson.grade || ':' || lesson.lesson_number), 17, 4) || '-' ||
     substr(md5('mau-curated-video:' || lesson.course_id || ':' || lesson.grade || ':' || lesson.lesson_number), 21, 12))::uuid AS seeded_video_id,
    author.id AS teacher_id
  FROM lesson_seed AS lesson
  CROSS JOIN author
)
INSERT INTO public.videos(
  video_id, course_id, teacher_id, grade, chapter, chapter_am, title, title_am,
  description, description_am,
  video_url, thumbnail_url, duration_seconds, is_published, created_at, updated_at
)
SELECT
  seeded_video_id,
  course_id,
  teacher_id,
  grade,
  chapter,
  chapter_am,
  title,
  title_am,
  'Curated Grade ' || grade::text || ' curriculum lesson.',
  'የ8ኛ ክፍል የተመረጠ የሥርዓተ ትምህርት ትምህርት።',
  video_url,
  'https://i.ytimg.com/vi/' || video_id || '/hqdefault.jpg',
  duration_seconds,
  true,
  '2025-01-01T00:00:00Z'::timestamptz,
  now()
FROM seeded
ON CONFLICT (video_id) DO UPDATE
SET course_id = EXCLUDED.course_id,
    teacher_id = EXCLUDED.teacher_id,
    grade = EXCLUDED.grade,
    chapter = EXCLUDED.chapter,
    chapter_am = EXCLUDED.chapter_am,
    title = EXCLUDED.title,
    title_am = EXCLUDED.title_am,
    description = EXCLUDED.description,
    description_am = EXCLUDED.description_am,
    video_url = EXCLUDED.video_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    duration_seconds = EXCLUDED.duration_seconds,
    is_published = true,
    updated_at = now();

WITH subjects(course_id, course_name, grade, grade_label) AS (
  VALUES
    ('Mathematics', 'Mathematics', 8, 'Grade 8'),
    ('English', 'English', 8, 'Grade 8'),
    ('General Science', 'General Science', 8, 'Grade 8'),
    ('ሕብረተሰብ', 'ሕብረተሰብ', 8, 'Grade 8'),
    ('Citizenship', 'Citizenship', 8, 'Grade 8'),
    ('አማርኛ', 'አማርኛ', 8, 'Grade 8')
),
assessments(seed_key, exam_type, title_template, chapter, duration_minutes, exam_year, difficulty, exam_mode, is_comprehensive) AS (
  VALUES
    ('chapter-1', 'CHAPTER_QUIZ', 'Chapter 1 Knowledge Check', 'Chapter 1: Foundations', 20, NULL::text, 'Foundational', 'practice', false),
    ('chapter-2', 'CHAPTER_QUIZ', 'Chapter 2 Application Quiz', 'Chapter 2: Applications', 25, NULL::text, 'Standard', 'practice', false),
    ('regional-2015', 'PAST_EXAM', 'Grade 8 Regional Ministry Examination (2015 E.C.)', 'Regional examination', 60, '2015 E.C.', 'Advanced', 'regional_exam', false),
    ('regional-2016', 'PAST_EXAM', 'Grade 8 Regional Ministry Examination (2016 E.C.)', 'Regional examination', 60, '2016 E.C.', 'Advanced', 'regional_exam', false),
    ('regional-2017', 'PAST_EXAM', 'Grade 8 Regional Ministry Examination (2017 E.C.)', 'Regional examination', 60, '2017 E.C.', 'Advanced', 'regional_exam', false),
    ('regional-2018', 'PAST_EXAM', 'Grade 8 Regional Ministry Examination (2018 E.C.)', 'Regional examination', 60, '2018 E.C.', 'Advanced', 'regional_exam', false),
    ('regional-2019', 'PAST_EXAM', 'Grade 8 Regional Ministry Examination (2019 E.C.)', 'Regional examination', 60, '2019 E.C.', 'Advanced', 'regional_exam', false),
    ('mock-2015', 'CHAPTER_QUIZ', 'Grade 8 Official Regional Timed Mock Exam (2015 E.C.)', 'Regional mock examination', 60, '2015 E.C.', 'Advanced', 'mock_exam', false),
    ('mock-2016', 'CHAPTER_QUIZ', 'Grade 8 Official Regional Timed Mock Exam (2016 E.C.)', 'Regional mock examination', 60, '2016 E.C.', 'Advanced', 'mock_exam', false),
    ('mock-2017', 'CHAPTER_QUIZ', 'Grade 8 Official Regional Timed Mock Exam (2017 E.C.)', 'Regional mock examination', 60, '2017 E.C.', 'Advanced', 'mock_exam', false),
    ('mock-2018', 'CHAPTER_QUIZ', 'Grade 8 Official Regional Timed Mock Exam (2018 E.C.)', 'Regional mock examination', 60, '2018 E.C.', 'Advanced', 'mock_exam', false),
    ('mock-2019', 'CHAPTER_QUIZ', 'Grade 8 Official Regional Timed Mock Exam (2019 E.C.)', 'Regional mock examination', 60, '2019 E.C.', 'Advanced', 'mock_exam', false),
    ('comprehensive-2015', 'CHAPTER_QUIZ', 'All-Subject Comprehensive Model Exam (2015 E.C.)', 'Comprehensive examination', 90, '2015 E.C.', 'Advanced', 'mock_exam', true),
    ('comprehensive-2016', 'CHAPTER_QUIZ', 'All-Subject Comprehensive Model Exam (2016 E.C.)', 'Comprehensive examination', 90, '2016 E.C.', 'Advanced', 'mock_exam', true),
    ('comprehensive-2017', 'CHAPTER_QUIZ', 'All-Subject Comprehensive Model Exam (2017 E.C.)', 'Comprehensive examination', 90, '2017 E.C.', 'Advanced', 'mock_exam', true),
    ('comprehensive-2018', 'CHAPTER_QUIZ', 'All-Subject Comprehensive Model Exam (2018 E.C.)', 'Comprehensive examination', 90, '2018 E.C.', 'Advanced', 'mock_exam', true),
    ('comprehensive-2019', 'CHAPTER_QUIZ', 'All-Subject Comprehensive Model Exam (2019 E.C.)', 'Comprehensive examination', 90, '2019 E.C.', 'Advanced', 'mock_exam', true)
),
localized_assessments AS (
  SELECT
    assessment.*,
    CASE
      WHEN seed_key = 'chapter-1' THEN 'የምዕራፍ 1 የእውቀት ፈተና'
      WHEN seed_key = 'chapter-2' THEN 'የምዕራፍ 2 የተግባር ፈተና'
      WHEN seed_key LIKE 'regional-%' THEN
        '8ኛ ክፍል የክልል ሚኒስቴር ፈተና (' ||
        split_part(seed_key, '-', 2) || ' ዓ.ም.)'
      WHEN seed_key LIKE 'mock-%' THEN
        '8ኛ ክፍል ይፋዊ የክልል የጊዜ ገደብ ያለው የልምምድ ፈተና (' ||
        split_part(seed_key, '-', 2) || ' ዓ.ም.)'
      ELSE
        'የሁሉም ትምህርቶች አጠቃላይ የሞዴል ፈተና (' ||
        split_part(seed_key, '-', 2) || ' ዓ.ም.)'
    END AS title_template_am,
    CASE
      WHEN seed_key = 'chapter-1' THEN 'ምዕራፍ 1፡ መሠረታዊ ጽንሰ ሀሳቦች'
      WHEN seed_key = 'chapter-2' THEN 'ምዕራፍ 2፡ ተግባራዊ አተገባበር'
      WHEN seed_key LIKE 'regional-%' THEN 'የክልል ፈተና'
      WHEN seed_key LIKE 'mock-%' THEN 'የክልል ልምምድ ፈተና'
      ELSE 'አጠቃላይ ፈተና'
    END AS chapter_am
  FROM assessments AS assessment
),
author AS (
  SELECT id
  FROM public.users
  WHERE role IN ('Teacher', 'Admin') AND status = 'Active'
  ORDER BY CASE WHEN role = 'Teacher' THEN 0 ELSE 1 END, created_at, id
  LIMIT 1
),
seeded AS (
  SELECT
    (substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 1, 8) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 9, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 13, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 17, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 21, 12))::uuid AS quiz_id,
    subject.course_id,
    subject.grade,
    assessment.*,
    author.id AS teacher_id
  FROM subjects AS subject
  CROSS JOIN localized_assessments AS assessment
  CROSS JOIN author
  WHERE (assessment.exam_mode = 'practice' OR subject.grade = 8)
    AND (NOT assessment.is_comprehensive OR subject.course_id = 'Mathematics')
)
INSERT INTO public.quizzes(
  quiz_id, course_id, teacher_id, grade, exam_type, exam_year, exam_mode,
  is_comprehensive, title, title_am, chapter, chapter_am, duration_minutes,
  difficulty, is_published,
  created_at, updated_at
)
SELECT
  quiz_id,
  course_id,
  teacher_id,
  grade,
  exam_type,
  exam_year,
  exam_mode,
  is_comprehensive,
  replace(title_template, '{grade}', grade::text),
  replace(title_template_am, '{grade}', grade::text),
  chapter,
  chapter_am,
  CASE
    WHEN is_comprehensive THEN 90
    WHEN course_id = 'Mathematics' THEN 90
    WHEN course_id = 'Citizenship' THEN 50
    ELSE 60
  END,
  difficulty,
  true,
  '2025-01-01T00:00:00Z'::timestamptz,
  now()
FROM seeded
ON CONFLICT (quiz_id) DO UPDATE
SET difficulty = EXCLUDED.difficulty,
    exam_mode = EXCLUDED.exam_mode,
    is_comprehensive = EXCLUDED.is_comprehensive,
    title_am = EXCLUDED.title_am,
    chapter_am = EXCLUDED.chapter_am,
    is_published = true,
    updated_at = now();

WITH subjects(course_id, course_name, grade) AS (
  VALUES
    ('Mathematics', 'Mathematics', 8),
    ('English', 'English', 8),
    ('General Science', 'General Science', 8),
    ('ሕብረተሰብ', 'ሕብረተሰብ', 8),
    ('Citizenship', 'Citizenship', 8),
    ('አማርኛ', 'አማርኛ', 8)
),
assessments(seed_key, is_comprehensive) AS (
  VALUES
    ('chapter-1', false),
    ('chapter-2', false),
    ('regional-2015', false),
    ('regional-2016', false),
    ('regional-2017', false),
    ('regional-2018', false),
    ('regional-2019', false),
    ('mock-2015', false),
    ('mock-2016', false),
    ('mock-2017', false),
    ('mock-2018', false),
    ('mock-2019', false),
    ('comprehensive-2015', true),
    ('comprehensive-2016', true),
    ('comprehensive-2017', true),
    ('comprehensive-2018', true),
    ('comprehensive-2019', true)
),
templates(course_name, question_no, question_text, option_a, option_b, option_c, option_d, correct_answer, explanation) AS (
  VALUES
    ('Mathematics', 1, 'Which fraction is equivalent to 3/4?', '6/8', '3/8', '4/3', '5/8', 'A', 'Multiply the numerator and denominator of 3/4 by 2 to get 6/8.'),
    ('Mathematics', 2, 'What is the perimeter of a rectangle that is 5 cm long and 3 cm wide?', '8 cm', '15 cm', '16 cm', '30 cm', 'C', 'Perimeter is 2 × (length + width), so 2 × (5 + 3) = 16 cm.'),
    ('Mathematics', 3, 'What is 25% of 80?', '15', '20', '25', '40', 'B', '25% is one quarter; 80 ÷ 4 = 20.'),
    ('Mathematics', 4, 'Which fraction is equal to 0.6?', '3/5', '6/100', '2/5', '5/6', 'A', '0.6 is 6/10, which simplifies to 3/5.'),
    ('English', 1, 'Which sentence has correct subject-verb agreement?', 'The learners studies daily.', 'The learner study daily.', 'The learners study daily.', 'The learner studying daily.', 'C', 'The plural subject “learners” takes the verb “study.”'),
    ('English', 2, 'What is the main idea of a paragraph?', 'A minor detail', 'The central point', 'The final punctuation mark', 'A list of difficult words', 'B', 'The main idea is the central point supported by the paragraph details.'),
    ('English', 3, 'Which word is closest in meaning to “careful”?', 'Cautious', 'Careless', 'Noisy', 'Rapid', 'A', '“Cautious” means taking care to avoid mistakes or danger.'),
    ('English', 4, 'Which punctuation mark usually ends a direct question?', 'Comma', 'Question mark', 'Full stop', 'Colon', 'B', 'A direct question ends with a question mark.'),
    ('General Science', 1, 'Which variable should change in a fair test of how light affects seedlings?', 'The seed type', 'The amount of light', 'The soil type', 'The amount of water', 'B', 'Change only the amount of light and keep the other conditions the same.'),
    ('General Science', 2, 'Which tool is best for measuring the temperature of water?', 'Thermometer', 'Balance', 'Ruler', 'Magnifying glass', 'A', 'A thermometer measures temperature.'),
    ('General Science', 3, 'What do green plants use as a source of energy for photosynthesis?', 'Sunlight', 'Sound', 'Soil alone', 'Wind', 'A', 'Plants capture light energy to make food during photosynthesis.'),
    ('General Science', 4, 'Which organ pumps blood through the human body?', 'Lung', 'Heart', 'Stomach', 'Kidney', 'B', 'The heart pumps blood through the circulatory system.'),
    ('ሕብረተሰብ', 1, 'በካርታ ላይ የሰሜን አቅጣጫን የሚያሳየው ምንድን ነው?', 'የአቅጣጫ ጠቋሚ', 'የመጠን መለኪያ', 'የምልክት ቁልፍ', 'የርዕስ ማውጫ', 'A', 'የአቅጣጫ ጠቋሚ በካርታ ላይ ሰሜንን ያሳያል።'),
    ('ሕብረተሰብ', 2, 'የጋራ ባህል በማህበረሰብ ውስጥ ምን ይረዳል?', 'ሰዎችን ማለያየት', 'የታሪክና የልምድ ግንኙነትን ማጠናከር', 'መረጃን መደበቅ', 'ትብብርን ማቆም', 'B', 'የጋራ ባህል ታሪክንና የማህበረሰብ ግንኙነትን ያጠናክራል።'),
    ('ሕብረተሰብ', 3, 'በታሪክ ጥናት ውስጥ የቀድሞ ሰነዶች ምን ይሰጣሉ?', 'የተረጋገጠ ማስረጃ', 'የወደፊት ትንበያ ብቻ', 'የአየር ሁኔታ', 'የሂሳብ መለኪያ', 'A', 'የቀድሞ ሰነዶች ስለ ታሪክ ምርምር ማስረጃ ይሰጣሉ።'),
    ('ሕብረተሰብ', 4, 'በካርታ ላይ የመጠን መለኪያ ምን ያሳያል?', 'የቦታዎችን እውነተኛ ርቀት', 'የሰዎችን ቁጥር', 'የዓመቱን ወራት', 'የአየር ሙቀት', 'A', 'የመጠን መለኪያው በካርታ ላይ ያለውን ርቀት ከእውነተኛው ርቀት ጋር ያነጻጽራል።'),
    ('Citizenship', 1, 'Which action respects another learner’s right to speak?', 'Listening without interruption', 'Shouting over them', 'Taking their materials', 'Sharing private information', 'A', 'Listening respectfully allows others to express an opinion.'),
    ('Citizenship', 2, 'Which is a responsibility of a community member?', 'Protecting shared property', 'Ignoring safety rules', 'Damaging public spaces', 'Preventing others from participating', 'A', 'Caring for shared property supports the whole community.'),
    ('Citizenship', 3, 'Why are fair rules important?', 'They protect rights and guide responsible choices.', 'They remove all responsibilities.', 'They allow only one person to participate.', 'They replace respectful discussion.', 'A', 'Fair rules help protect people’s rights and set clear expectations.'),
    ('Citizenship', 4, 'Which practice supports a fair class decision?', 'Listening to different views before voting', 'Preventing some learners from speaking', 'Changing the result after voting', 'Ignoring the agreed rules', 'A', 'Listening to different views supports informed and fair participation.'),
    ('አማርኛ', 1, 'በ“ተማሪው መጽሐፉን አነበበ።” ዓረፍተ ነገር ውስጥ ግሱ የትኛው ነው?', 'ተማሪው', 'መጽሐፉን', 'አነበበ', 'ዓረፍተ ነገር', 'C', '“አነበበ” የተሰራውን ተግባር የሚገልጽ ግስ ነው።'),
    ('አማርኛ', 2, 'የ“ብዙ” ተቃራኒ ቃል የትኛው ነው?', 'ትልቅ', 'ጥቂት', 'ረጅም', 'ፈጣን', 'B', '“ጥቂት” ከ“ብዙ” ጋር ተቃራኒ ትርጉም አለው።'),
    ('አማርኛ', 3, 'በጽሑፍ ውስጥ ዋና ሀሳብን ለማግኘት ምን ይረዳል?', 'የአንቀጹን ዋና መልእክት መለየት', 'ሁሉንም ምልክቶች ማስወገድ', 'ርዕሱን ብቻ መተው', 'ቃላትን በዘፈቀደ መቀየር', 'A', 'ዋና ሀሳብ የጽሑፉን ማዕከላዊ መልእክት ይይዛል።'),
    ('አማርኛ', 4, '“ቤት” የሚለው ቃል በሰዋሰው የትኛው ዓይነት ነው?', 'ስም', 'ግስ', 'ቅጽል', 'ተውሳከ ግስ', 'A', '“ቤት” ሰውን፣ ቦታን ወይም ነገርን የሚሰይም ስም ነው။')
),
amharic_templates(course_name, question_no, question_text, option_a, option_b, option_c, option_d) AS (
  VALUES
    ('Mathematics', 1, 'ከ3/4 ጋር እኩል የሆነው ክፍልፋይ የትኛው ነው?', '6/8', '3/8', '4/3', '5/8'),
    ('Mathematics', 2, 'ርዝመቱ 5 ሴ.ሜ እና ወርዱ 3 ሴ.ሜ የሆነ አራት ማዕዘን ዙሪያ ስንት ነው?', '8 ሴ.ሜ', '15 ሴ.ሜ', '16 ሴ.ሜ', '30 ሴ.ሜ'),
    ('Mathematics', 3, 'የ80 25% ስንት ነው?', '15', '20', '25', '40'),
    ('Mathematics', 4, 'ከ0.6 ጋር እኩል የሆነው ክፍልፋይ የትኛው ነው?', '3/5', '6/100', '2/5', '5/6'),
    ('English', 1, 'የትኛው ዓረፍተ ነገር ትክክለኛ የባለቤትና ግስ ስምምነት አለው?', 'ተማሪዎቹ በየቀኑ ያጠናል።', 'ተማሪው በየቀኑ ያጠናሉ።', 'ተማሪዎቹ በየቀኑ ያጠናሉ።', 'ተማሪው በየቀኑ እያጠና።'),
    ('English', 2, 'የአንቀጽ ዋና ሀሳብ ምንድን ነው?', 'ትንሽ ዝርዝር', 'ዋናው ነጥብ', 'የመጨረሻው ሥርዓተ ነጥብ', 'አስቸጋሪ ቃላት ዝርዝር'),
    ('English', 3, 'ከ“ጥንቃቄ ያለው” ጋር በትርጉም የሚቀራረበው ቃል የትኛው ነው?', 'ተጠንቃቂ', 'ግዴለሽ', 'ጫጫታ የሚያደርግ', 'ፈጣን'),
    ('English', 4, 'ቀጥተኛ ጥያቄን ብዙ ጊዜ የሚያበቃው የትኛው ሥርዓተ ነጥብ ነው?', 'ነጠላ ሰረዝ', 'የጥያቄ ምልክት', 'ነጥብ', 'ሁለት ነጥብ'),
    ('General Science', 1, 'ብርሃን በችግኞች ላይ ያለውን ተፅዕኖ በትክክል ለመፈተሽ የትኛው ተለዋዋጭ መቀየር አለበት?', 'የዘሩ ዓይነት', 'የብርሃን መጠን', 'የአፈሩ ዓይነት', 'የውሃ መጠን'),
    ('General Science', 2, 'የውሃን ሙቀት ለመለካት የትኛው መሣሪያ ተስማሚ ነው?', 'ቴርሞሜትር', 'ሚዛን', 'ማስመሪያ', 'ማጉያ መነጽር'),
    ('General Science', 3, 'አረንጓዴ ተክሎች ለፎቶሲንተሲስ ኃይልን ከየት ያገኛሉ?', 'የፀሐይ ብርሃን', 'ድምፅ', 'አፈር ብቻ', 'ነፋስ'),
    ('General Science', 4, 'ደምን በሰውነት ውስጥ የሚያስተላልፈው የትኛው አካል ነው?', 'ሳንባ', 'ልብ', 'ሆድ', 'ኩላሊት'),
    ('Citizenship', 1, 'የሌላ ተማሪን የመናገር መብት የሚያከብረው የትኛው ተግባር ነው?', 'ሳያቋርጡ ማዳመጥ', 'በእሱ ላይ መጮህ', 'ዕቃዎቹን መውሰድ', 'የግል መረጃን ማጋራት'),
    ('Citizenship', 2, 'የማህበረሰብ አባል ኃላፊነት የትኛው ነው?', 'የጋራ ንብረትን መጠበቅ', 'የደህንነት ደንቦችን መተው', 'የሕዝብ ቦታዎችን ማበላሸት', 'ሌሎች እንዳይሳተፉ መከልከል'),
    ('Citizenship', 3, 'ፍትሃዊ ደንቦች ለምን አስፈላጊ ናቸው?', 'መብቶችን ይጠብቃሉ እና ኃላፊነት ያለው ምርጫን ይመራሉ።', 'ሁሉንም ኃላፊነቶች ያስወግዳሉ።', 'አንድ ሰው ብቻ እንዲሳተፍ ያደርጋሉ።', 'አክብሮታዊ ውይይትን ይተካሉ።'),
    ('Citizenship', 4, 'ፍትሃዊ የክፍል ውሳኔን የሚደግፈው የትኛው ልምድ ነው?', 'ድምፅ ከመስጠት በፊት የተለያዩ አስተያየቶችን ማዳመጥ', 'አንዳንድ ተማሪዎች እንዳይናገሩ መከልከል', 'ከድምፅ በኋላ ውጤቱን መቀየር', 'የተስማማንባቸውን ደንቦች መተው')
),
localized_templates AS (
  SELECT
    template.*,
    coalesce(am.question_text, template.question_text) AS question_text_am,
    jsonb_build_array(
      coalesce(am.option_a, template.option_a),
      coalesce(am.option_b, template.option_b),
      coalesce(am.option_c, template.option_c),
      coalesce(am.option_d, template.option_d)
    ) AS options_am
  FROM templates AS template
  LEFT JOIN amharic_templates AS am
    ON am.course_name = template.course_name
   AND am.question_no = template.question_no
),
seeded_quizzes AS (
  SELECT
    (substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 1, 8) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 9, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 13, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 17, 4) || '-' ||
     substr(md5('mau-curriculum-assessment:' || subject.course_id || ':' || subject.grade || ':' || assessment.seed_key), 21, 12))::uuid AS quiz_id,
    subject.course_name,
    assessment.is_comprehensive
  FROM subjects AS subject
  CROSS JOIN assessments AS assessment
  WHERE (assessment.seed_key LIKE 'chapter-%' OR subject.grade = 8)
    AND (NOT assessment.is_comprehensive OR subject.course_id = 'Mathematics')
),
questions_to_seed AS (
  SELECT
    quiz.quiz_id,
    template.question_no,
    template.question_text,
    template.question_text_am,
    template.options_am,
    template.option_a,
    template.option_b,
    template.option_c,
    template.option_d,
    template.correct_answer,
    template.explanation
  FROM seeded_quizzes AS quiz
  JOIN localized_templates AS template ON template.course_name = quiz.course_name
  WHERE NOT quiz.is_comprehensive
  UNION ALL
  SELECT
    quiz.quiz_id,
    sequence.question_no,
    template.question_text,
    template.question_text_am,
    template.options_am,
    template.option_a,
    template.option_b,
    template.option_c,
    template.option_d,
    template.correct_answer,
    template.explanation
  FROM seeded_quizzes AS quiz
  CROSS JOIN generate_series(1, 60) AS sequence(question_no)
  JOIN localized_templates AS template
    ON template.course_name = (ARRAY[
      'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
      'Citizenship', 'አማርኛ'
    ])[((sequence.question_no - 1) % 6) + 1]
   AND template.question_no = ((sequence.question_no - 1) % 4) + 1
  WHERE quiz.is_comprehensive
)
INSERT INTO public.questions(
  question_id, quiz_id, question_text, question_text_am, options_am,
  option_a, option_b, option_c, option_d,
  correct_answer, explanation, created_at, updated_at
)
SELECT
  (substr(md5('mau-curriculum-question:' || question.quiz_id::text || ':' || question.question_no), 1, 8) || '-' ||
   substr(md5('mau-curriculum-question:' || question.quiz_id::text || ':' || question.question_no), 9, 4) || '-' ||
   substr(md5('mau-curriculum-question:' || question.quiz_id::text || ':' || question.question_no), 13, 4) || '-' ||
   substr(md5('mau-curriculum-question:' || question.quiz_id::text || ':' || question.question_no), 17, 4) || '-' ||
   substr(md5('mau-curriculum-question:' || question.quiz_id::text || ':' || question.question_no), 21, 12))::uuid,
  question.quiz_id,
  question.question_text,
  question.question_text_am,
  question.options_am,
  question.option_a,
  question.option_b,
  question.option_c,
  question.option_d,
  question.correct_answer,
  question.explanation,
  '2025-01-01T00:00:00Z'::timestamptz,
  now()
FROM questions_to_seed AS question
ON CONFLICT (question_id) DO UPDATE
SET question_text_am = EXCLUDED.question_text_am,
    options_am = EXCLUDED.options_am,
    updated_at = now();
