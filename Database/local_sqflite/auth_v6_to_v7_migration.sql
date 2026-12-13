-- Persist the user's selected language with the cached local session.
ALTER TABLE auth_session
  ADD COLUMN preferred_language TEXT NOT NULL DEFAULT 'en'
    CHECK (preferred_language IN ('en', 'am'));
PRAGMA user_version = 7;
