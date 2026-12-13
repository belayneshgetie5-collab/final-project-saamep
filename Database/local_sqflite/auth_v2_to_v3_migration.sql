-- Apply once to a version 2 local auth database.
PRAGMA foreign_keys = ON;
BEGIN TRANSACTION;

ALTER TABLE auth_session
  ADD COLUMN session_cache_minutes INTEGER NOT NULL DEFAULT 1440
  CHECK (session_cache_minutes BETWEEN 5 AND 10080);

PRAGMA user_version = 3;
COMMIT;
