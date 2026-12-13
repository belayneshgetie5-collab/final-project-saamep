ALTER TABLE auth_session ADD COLUMN parent_id_code TEXT;
PRAGMA user_version = 8;
