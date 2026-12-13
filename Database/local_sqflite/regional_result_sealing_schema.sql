-- Local learning-cache mirror only. Supabase remains authoritative.
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS quiz_attempts (
  id TEXT PRIMARY KEY NOT NULL,
  student_id TEXT NOT NULL,
  quiz_id TEXT,
  subject TEXT NOT NULL,
  assessment TEXT NOT NULL,
  score INTEGER NOT NULL CHECK (score >= 0),
  total_questions INTEGER NOT NULL CHECK (total_questions > 0),
  percentage REAL NOT NULL CHECK (percentage BETWEEN 0 AND 100),
  answers TEXT NOT NULL DEFAULT '[]',
  review TEXT NOT NULL DEFAULT '[]',
  exam_mode TEXT NOT NULL DEFAULT 'practice'
    CHECK (exam_mode IN ('practice', 'mock_exam', 'regional_exam')),
  exam_year TEXT CHECK (
    exam_year IS NULL OR exam_year IN (
      '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
    )
  ),
  release_status TEXT NOT NULL DEFAULT 'released'
    CHECK (release_status IN ('released', 'pending_release', 'published')),
  published_at TEXT,
  published_by_admin_id TEXT,
  completed_at TEXT NOT NULL,
  CHECK (
    (exam_mode = 'regional_exam'
      AND exam_year IS NOT NULL
      AND release_status IN ('pending_release', 'published'))
    OR (exam_mode <> 'regional_exam' AND release_status = 'released')
  ),
  CHECK (
    release_status <> 'pending_release'
    OR (published_at IS NULL AND published_by_admin_id IS NULL)
  )
);

CREATE TABLE IF NOT EXISTS official_regional_results (
  id TEXT PRIMARY KEY NOT NULL,
  student_id TEXT NOT NULL,
  student_username TEXT NOT NULL,
  roll_no TEXT,
  exam_year TEXT NOT NULL CHECK (exam_year IN (
    '2015 E.C.', '2016 E.C.', '2017 E.C.', '2018 E.C.', '2019 E.C.'
  )),
  subject TEXT NOT NULL CHECK (subject IN (
    'Mathematics', 'English', 'General Science', 'ሕብረተሰብ',
    'Citizenship', 'አማርኛ'
  )),
  score INTEGER NOT NULL CHECK (score >= 0),
  total_questions INTEGER NOT NULL CHECK (total_questions > 0),
  percentage REAL NOT NULL CHECK (percentage BETWEEN 0 AND 100),
  status TEXT NOT NULL CHECK (status IN ('Promoted', 'Needs Support')),
  source TEXT NOT NULL CHECK (source IN ('submitted_exam', 'admin_upload')),
  published_at TEXT NOT NULL,
  published_by_admin_id TEXT NOT NULL,
  UNIQUE (student_id, exam_year, subject),
  CHECK (score <= total_questions)
);

CREATE INDEX IF NOT EXISTS idx_local_quiz_attempts_release
  ON quiz_attempts(release_status, exam_year, subject);
