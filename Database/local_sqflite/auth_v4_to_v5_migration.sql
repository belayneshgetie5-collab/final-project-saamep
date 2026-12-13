ALTER TABLE auth_session ADD COLUMN relation TEXT;
PRAGMA user_version = 5;
