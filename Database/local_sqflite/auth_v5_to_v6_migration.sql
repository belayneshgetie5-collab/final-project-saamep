ALTER TABLE auth_session ADD COLUMN grade_section TEXT;
ALTER TABLE auth_session ADD COLUMN gender TEXT;
PRAGMA user_version = 6;
