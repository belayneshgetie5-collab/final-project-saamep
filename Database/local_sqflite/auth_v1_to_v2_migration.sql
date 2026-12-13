-- Version 1 cached multiple profiles and links but had no authenticated-session
-- or registration queue contract. Clear that untrusted cache and repopulate
-- auth_session only after GET /auth/profile succeeds. Secure-storage queue data
-- remains outside SQLite and is not modified here.
PRAGMA foreign_keys = ON;
DROP TABLE IF EXISTS parent_student_link_cache;
DROP TABLE IF EXISTS auth_profile_cache;

CREATE TABLE IF NOT EXISTS auth_session (
  session_id INTEGER PRIMARY KEY CHECK (session_id = 1),
  user_id TEXT NOT NULL,
  username TEXT NOT NULL,
  full_name TEXT NOT NULL,
  role TEXT NOT NULL COLLATE NOCASE CHECK (role IN ('Student', 'Teacher', 'Parent', 'Admin')),
  status TEXT NOT NULL COLLATE NOCASE CHECK (status IN ('Pending', 'Active', 'Blocked')),
  school TEXT NOT NULL,
  must_change_password INTEGER NOT NULL CHECK (must_change_password IN (0, 1)),
  cached_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS registration_queue (
  id TEXT PRIMARY KEY NOT NULL,
  state TEXT NOT NULL DEFAULT 'queued' CHECK (state = 'queued'),
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_registration_queue_created_at
  ON registration_queue(created_at);
PRAGMA user_version = 2;
