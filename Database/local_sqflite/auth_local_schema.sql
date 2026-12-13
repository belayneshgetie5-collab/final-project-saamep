-- Local-only authentication cache. Firebase Auth owns credentials and tokens.
-- Schema version 9; v1 upgrades use the ordered v1-to-v9 migration scripts.
-- Registration credentials and security answers must never be written to SQLite;
-- Flutter stores queued registration payloads encrypted in flutter_secure_storage
-- at key registration_queue_<id>.
PRAGMA foreign_keys = ON;
PRAGMA user_version = 9;

CREATE TABLE IF NOT EXISTS auth_session (
  session_id INTEGER PRIMARY KEY CHECK (session_id = 1),
  user_id TEXT NOT NULL,
  username TEXT NOT NULL,
  full_name TEXT NOT NULL,
  role TEXT NOT NULL COLLATE NOCASE CHECK (role IN ('Student', 'Teacher', 'Parent', 'Admin')),
  status TEXT NOT NULL COLLATE NOCASE CHECK (status IN ('Pending', 'Active', 'Blocked')),
  school TEXT NOT NULL,
  must_change_password INTEGER NOT NULL CHECK (must_change_password IN (0, 1)),
  session_cache_minutes INTEGER NOT NULL DEFAULT 1440
    CHECK (session_cache_minutes BETWEEN 5 AND 10080),
  specialization TEXT,
  relation TEXT,
  grade_section TEXT,
  gender TEXT,
  preferred_language TEXT NOT NULL DEFAULT 'en'
    CHECK (preferred_language IN ('en', 'am')),
  parent_id_code TEXT,
  cached_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS registration_queue (
  id TEXT PRIMARY KEY NOT NULL,
  state TEXT NOT NULL DEFAULT 'queued' CHECK (state = 'queued'),
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_registration_queue_created_at
  ON registration_queue(created_at);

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
