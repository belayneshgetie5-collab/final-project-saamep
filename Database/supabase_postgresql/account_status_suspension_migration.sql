-- Run after auth_and_users_schema.sql to normalize the legacy Blocked value.
BEGIN;

ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_status_check;
UPDATE public.users SET status = 'Suspended' WHERE status = 'Blocked';
ALTER TABLE public.users
  ADD CONSTRAINT users_status_check
  CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected'));

ALTER TABLE public.parent_student_links
  DROP CONSTRAINT IF EXISTS parent_student_links_status_check;
UPDATE public.parent_student_links SET status = 'Suspended' WHERE status = 'Blocked';
ALTER TABLE public.parent_student_links
  ADD CONSTRAINT parent_student_links_status_check
  CHECK (status IN ('Pending', 'Active', 'Suspended', 'Blocked', 'Rejected'));

COMMIT;
