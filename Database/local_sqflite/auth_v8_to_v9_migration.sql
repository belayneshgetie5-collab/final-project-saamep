CREATE TABLE IF NOT EXISTS parent_student_links (
  id TEXT PRIMARY KEY NOT NULL,
  parent_user_id TEXT NOT NULL,
  student_user_id TEXT,
  student_username TEXT NOT NULL,
  parent_id_code TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' COLLATE NOCASE
    CHECK (status IN ('pending', 'approved')),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_parent_student_request
  ON parent_student_links(parent_user_id, lower(student_username));

PRAGMA user_version = 9;
