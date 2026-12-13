# SAAMEP backend

Firebase Cloud Functions v2 (Node.js 20) provides the REST API under the
deployed `api` function URL. Supabase PostgreSQL is authoritative for account
roles, statuses, role profiles, recovery data, and parent-student links. Firebase
Authentication owns credentials; Firestore is a server-written profile mirror.

## Setup

1. Apply `../Database/supabase_postgresql/auth_and_users_schema.sql` to the new
   Supabase project, then apply
   `../Database/supabase_postgresql/teacher_profile_migration.sql`,
   `../Database/supabase_postgresql/admin_panel_migration.sql`, and
   `../Database/supabase_postgresql/learning_module_migration.sql` in that order.
   Then apply `../Database/supabase_postgresql/grade8_scope_migration.sql` and
   `../Database/supabase_postgresql/bilingual_language_migration.sql`.
2. Set `SUPABASE_SERVICE_ROLE_KEY` with
   `firebase functions:secrets:set SUPABASE_SERVICE_ROLE_KEY`.
   For deployed Explain This support, also set
   `firebase functions:secrets:set GROQ_API_KEY`. Locally, set the key only in
   the untracked `backend/.env`; without it, the API starts normally and
   explanations return a structured unavailable response.
3. Configure `SUPABASE_URL`, `CORS_ORIGINS`, and
   `MAU_SCHOOL_NAME=MAU Community School` in the Functions environment. The
   school config defaults to and rejects any value other than the exact name.
   For emulator use, copy `.env.example` to `.env`; keep it untracked. Never
   put cloud-service credentials in Flutter configuration.
   Configure regional-paper PINs in the Functions environment or Secret
   Manager using `SAAMEP_EXAM_PIN_<SUBJECTCODE>_<YEAR>` (for example,
   `SAAMEP_EXAM_PIN_SCI_2018`). `SAAMEP_EXAM_SESSION_PIN` is an optional shared
   fallback; `SAAMEP_EXAM_SESSION_SECRET` signs exam sessions and should be a
   high-entropy secret in hosted environments.
4. From this directory run `npm install`, `npm test`, `npm run build`, then
   `firebase deploy --only functions`. This deploys the REST API and daily
   rate-limit cleanup. Enable Cloud Scheduler. Grant the Functions service
   identity only the required Auth and Firestore access.
5. Apply `../Database/firebase_firestore/firestore.rules`. Rules deny all
   client reads and writes. Flutter must remove direct Firestore reads and use
   the profile gate; the trusted backend maintains the mirror.

No live credentials are included. Groq readiness is isolated to
`infrastructure/groq-adapter.ts`; it receives no user, profile, or auth data.

## Roles and account statuses

The database and backend model all four roles: `Student`, `Teacher`, `Parent`,
and `Admin`. Public registration accepts only `Student` and `Parent`. Role data
is normalized into one-to-one `student_profiles`, `teacher_profiles`,
`parent_profiles`, and `admin_profiles` tables keyed by `users.id`. Student
`grade_section` is required. Teacher and Admin identities are provisioned by a
trusted operator, never by public registration. Bootstrap the first Admin by
creating the Firebase identity, an Active Admin `users` row, and its matching
`admin_profiles` row in one trusted database transaction; then set its Firebase
claims server-side.

The only account statuses are `Pending`, `Active`, and `Blocked`. Profile access
returns HTTP 200 only for Active accounts. Pending and Blocked are denied with
`pending_approval` and `account_blocked`, respectively. Firestore mirrors
lowercase role and status (`student` / `active`); the REST profile JSON preserves
canonical role/status values and clients should compare them case-insensitively.

## Flutter API contract

Base URL is the deployed `api` function URL. JSON errors have
`{ "error": { "code": "...", "message": "..." } }`. Use HTTPS.

### Materials and learning

The learning API is backed by Supabase PostgreSQL. `GET /learning/materials`
supports `subject`, `grade`, and `chapter` filters. Teacher/Admin uploads use
`POST /api/materials/upload` with multipart fields `file`, `title`, `type`,
`subject`, `grade`, `chapter`, `book_category`, `teacher_id`, and `source_type`.
Accepted files are PDF, DOC, and DOCX up to 100 MiB. The authenticated user
determines the database owner; the submitted `teacher_id` is not trusted.
`POST /api/materials/link` stores a Book PDF or Google Drive link. Metadata and
storage references are persisted in `learning_materials`; binary files are
never placed in JSON/database documents. Multipart files are streamed to a
temporary file before being copied to local storage or uploaded to Supabase.
Set `MATERIAL_STORAGE=local` for
`backend/uploads/materials/` or `MATERIAL_STORAGE=supabase` for the public-read,
service-role-write `materials` bucket. The migration configures the bucket limit
to 100 MiB. Local file storage does not require Supabase Storage, but the
backend still requires Supabase PostgreSQL credentials for authenticated roles
and persistent material metadata.

`GET /api/student/analytics` (also available at `/api/analytics`) is restricted
to active Grade 8 students at MAU Community School. It aggregates completed
quiz attempts, persisted chapter performance, and attempt review records. Its
six-subject mastery entries include `average`, `attempts`, and `status`;
unattempted subjects return `0` and `Not Started`. Chapter mastery uses stored
performance aggregates, falling back to scored review answers only when an
aggregate is absent. Ministry readiness is the average of recorded past-exam
attempts and is `0` when none exist.

The Grade 8 Regional & Mock Exam Portal is limited to Active students at MAU
Community School. `GET /learning/student/exams` lists only published 2015–2019
E.C. Grade 8 papers. Regional papers require an ethics certification and the
matching subject/year PIN before `POST /learning/student/exams/:examId/unlock`
returns question prompts and options; answer keys remain server-side.
`POST /learning/student/exams/:examId/submit` requires the signed, student- and
paper-bound session token returned by unlock. Mock results remain instant.
Regional submissions are scored server-side, stored as sealed
`pending_release` attempts, and return no score or answer details until an
administrator publishes them.

Apply `Database/supabase_postgresql/regional_result_sealing_migration.sql`
after the learning-module migration. It adds release metadata, the official
result upsert table, and the optional student `roll_no` lookup. Administrators
can list and filter results at `GET /api/admin/regional-results`, publish
selected `attemptIds` or an `exam_year`/`subject` batch at
`POST /api/admin/regional-results/publish`, and import published results as
JSON or CSV at `POST /api/admin/regional-results/upload`. Imports require
`student_username` or `roll_no`, `exam_year`, `subject`, `score`, and
`total_questions` (the legacy `username` and `year` aliases are also accepted).
Regional attempts use `release_status` values `pending_release` and `published`;
ordinary quiz/mock attempts retain `released`. Published rows include the
student identifiers, `Promoted`/`Needs Support` status, publication metadata,
and `submitted_exam`/`admin_upload` source.

`GET /api/student/results` returns only the authenticated Grade 8 student's
published results, grouped by `exam_year` as well as in a flat compatibility
list, and score-free pending entries. Newly published results refresh student
analytics and may create the existing low-score study plan. A verified linked parent can
read published results at
`GET /api/parent/children/:studentId/results`. Unreleased regional attempts
are excluded from analytics and parent progress.

For local testing, copy `.env.example` to `.env`, add valid Supabase settings,
and set `MATERIAL_STORAGE=local`. Ensure Firebase Admin can verify the ID tokens
(Application Default Credentials or the Firebase Auth emulator), then run:

```powershell
cd backend
Copy-Item .env.example .env
# Fill in valid local Supabase credentials in .env before starting.
npm install
npm run start
```

The local server listens on `http://localhost:3000`. `GET /health` checks
connectivity to Supabase PostgreSQL and returns HTTP 200 only when the database
and `users` table are reachable; otherwise it returns HTTP 503. CORS accepts
HTTP origins on any `localhost` or `127.0.0.1` port, allows the `Authorization`,
`Content-Type`, and `Content-Disposition` headers, and exposes
`Content-Disposition` to the frontend. Flutter defaults to
`http://localhost:3000`; override it with `--dart-define=API_BASE_URL=...`.
Firebase web configuration is required for real authenticated API access.
Debug builds no longer
silently fall back to demo mode; opt in to the local demo with
`--dart-define=SAAMEP_DEMO_MODE=true`. For the real API:

The root `start_all.bat` launcher checks `/health` before launching Flutter.
It does not apply SQL on startup: Supabase schema migrations require the
project-owner connection and must be applied in the order listed above. Apply
`../Database/supabase_postgresql/curriculum_assessment_seed.sql` after
`learning_module_migration.sql` when the schema is ready. That seed is
idempotent, but the launcher does not execute it against an unverified database.

```powershell
cd frontend
flutter run -d chrome --web-port=8080 `
  --dart-define=API_BASE_URL=http://localhost:3000 `
  --dart-define=SAAMEP_FIREBASE_API_KEY=YOUR_FIREBASE_WEB_API_KEY `
  --dart-define=SAAMEP_FIREBASE_APP_ID=YOUR_FIREBASE_WEB_APP_ID `
  --dart-define=SAAMEP_FIREBASE_MESSAGING_SENDER_ID=YOUR_FIREBASE_SENDER_ID `
  --dart-define=SAAMEP_FIREBASE_PROJECT_ID=YOUR_FIREBASE_PROJECT_ID `
  --dart-define=SAAMEP_FIREBASE_AUTH_DOMAIN=YOUR_FIREBASE_AUTH_DOMAIN `
  --dart-define=SAAMEP_FIREBASE_STORAGE_BUCKET=YOUR_FIREBASE_STORAGE_BUCKET
```

### Register

`POST /auth/register`, with a required `Idempotency-Key` header (8–128
alphanumeric, `.`, `_`, `:`, or `-` characters). The key is not a JSON field;
the strict body schema rejects unknown fields. For offline queue retries, send
the queued `requestId`/SQLite `registration_queue.id` in this header.

```json
{
  "role": "Student",
  "fullName": "Example Learner",
  "username": "example.learner",
  "password": "at-least-12-characters",
  "school": "MAU Community School",
  "gradeSection": "Year 1 / Section A",
  "securityQuestion": "What was your first school?",
  "securityAnswer": "Example answer"
}
```

Only Student and Parent can register. Student requires `gradeSection`; Parent
requires `linkedStudentUsername` and must omit `gradeSection`. Parent linking
uses the exact existing Student username at the same school and records a
Pending link. The school must exactly equal `MAU Community School`. Usernames
are lowercase-normalized and unique; passwords are 12–128 characters.

The Firebase email is `${trimmedLowercaseUsername}@auth.saamep.invalid`. A
successful request returns HTTP 201 and exactly
`{ registrationId, username, role, status, school }`, with `status: "Pending"`.
The server stores the HMAC request fingerprint and completed response in the
same PostgreSQL transaction as the account, role profile, and optional link.
Retrying with the same key and same request replays that response rather than
returning `username_taken`; using the key for different data returns
`IDEMPOTENCY_KEY_REUSED`.

### Profile/login gate

After Firebase sign-in, call `GET /auth/profile` with
`Authorization: Bearer <Firebase ID token>`. The endpoint verifies the token
and reads Supabase. Only Active receives HTTP 200:
`{ id, username, fullName, role, status, school, mustChangePassword, sessionCacheMinutes, preferredLanguage }`.
Update the saved preference with authenticated
`PATCH /auth/profile/language` and `{ "preferredLanguage": "en" | "am" }`.
API messages and Explain This support Amharic or English; `?lang=am|en` takes
precedence over `Accept-Language`, then the saved preference, then English.
Pending returns HTTP 403 `pending_approval`; Blocked returns HTTP 403
`account_blocked`. On either failure, clear local authenticated state. Do not
authorize using cached profile or Firestore data.

### Recovery

`GET /auth/recovery-question?username=...` returns
`{ "question": "..." }` only. `POST /auth/recover` accepts
`{ username, securityAnswer, newPassword }`. Answers are bcrypt-hashed in
Supabase and compared case-insensitively. A correct answer updates the Firebase
password and revokes refresh tokens; Blocked accounts are denied.

### Administrator approvals

An Active Admin can call
`PUT /admin/users/{userId}/approval` with
`{ "approvalStatus": "Active" }` or `{ "approvalStatus": "Blocked" }`.
Supabase is checked for the Admin role/status. User status, Firebase claims, and
Firestore mirror are synchronized, with explicit compensation and error
logging on downstream failure. Approvals create idempotent verification events;
`POST /admin/users/{userId}/reject` removes a Pending registration and records
the rejection before deleting its identity. Parent-student links are separately reviewed at
`PUT /admin/parent-student-links/{linkId}/approval` using the same body; link
statuses are `Pending`, `Active`, or `Blocked`.

The Admin Panel API also exposes authenticated CRUD and query operations:
`GET /admin/users`, `POST /admin/users` (Admin-created Teachers),
`PUT|DELETE /admin/users/{userId}`, `POST /admin/users/{userId}/password-reset`,
`POST /admin/teachers`, `POST /admin/teachers/{userId}/reset-password`,
`GET /admin/students` (optional `section`, `gender`, `minScore`, and `maxScore`
filters), and `GET /admin/students/export` (UTF-8 BOM CSV with the same filters and optional
`lang=am|en`),
`POST /auth/complete-credential-setup`,
`GET|POST /admin/parent-student-links`,
`GET|POST /admin/scores`, `GET /admin/analytics`, `GET /admin/health`,
`GET|PUT /admin/settings`, and `GET /admin/database`. Database actions are
`POST /admin/database/seed`, `/backup`, and `/reset`. Backup snapshots are
stored in `admin_backups` without password hashes or authentication secrets;
reset is limited to rows tagged `demo_seed`.

`atRiskThreshold` is read by analytics, `approvalRequired=false` automatically
activates new registrations and their parent links, and
`sessionCacheMinutes` is returned by `/auth/profile` and enforced by the local
session cache.

## Local SQLite contract

`../Database/local_sqflite/auth_local_schema.sql` is version 6 and defines only
the frontend `auth_session` and `registration_queue` cache/queue contracts; it
is not a backend application database. For existing databases, apply the
ordered `auth_v1_to_v2_migration.sql` through
`auth_v5_to_v6_migration.sql` scripts. Registration credentials and security answers must
remain encrypted in `flutter_secure_storage` under
`registration_queue_<id>`, never in SQLite.

## Runtime protections

All API routes use explicit CORS origins, JSON schema validation, bounded JSON
bodies, no-store/security headers, and database-backed fixed-window rate limits.
Rate limits fail closed; their IP subjects are HMACed. CORS allows
`Authorization`, `Content-Type`, and `Idempotency-Key`. A daily scheduled
Function prunes expired rate-limit rows. Keep Firestore client rules deny-all;
Flutter profile authorization must use the gate API.
