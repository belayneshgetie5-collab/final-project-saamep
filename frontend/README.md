# SAAMEP Flutter frontend

The repository root contains a small Flutter launcher that delegates to this
package. From the repository root, add the selected SDK to the current
PowerShell session and run:

```powershell
$env:Path = 'C:\Users\belay\Downloads\flutter_windows_3.50.1-stable\flutter\bin;' + $env:Path
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8080
```

The `flutter` project entry point at the root forwards to `frontend/lib/main.dart`.
The frontend package continues to own the feature implementation and
dependencies. The root analyzer excludes the bundled Flutter SDK and backend
source so `flutter analyze` checks the app rather than unrelated SDK tests.

## Auth feature architecture

- `lib/app/`: application composition root and route wiring.
- `lib/core/`: shared theme, configuration, and offline/network utilities.
- `lib/features/auth/domain/`: pure-Dart entities, failures, repository
  contract, value objects, and use cases.
- `lib/features/auth/data/`: API/Firebase and local data sources, models, and
  repository implementations.
- `lib/features/auth/presentation/`: Provider state, screens, and presentation
  navigation metadata.
- `lib/features/demo/domain/`: demo entities and the repository contract.
- `lib/features/demo/data/`: the shared in-memory demo repository.
- `lib/features/demo/presentation/`: demo state provider and actor dashboards.
- `lib/features/admin/domain/`, `data/`, and `presentation/`: admin contracts,
  remote/local repositories, provider state, and the six-section Admin Panel.

Auth and demo presentation depend on domain contracts. Data implements the
repository contracts; `lib/main.dart` wires the auth, demo, and admin
implementations at startup.

## Chrome authentication setup

Chrome can render the login and registration screens without Firebase or API
configuration. In debug Web runs, if either is missing, the app enables local
demo mode. The role tabs prefill credentials, and quick-launch buttons open
each actor directly. Use `seble`, `teacher_abay`, `parent_mengstu`, or
`admin_mau` with `password123`.

In debug web runs without remote configuration, demo accounts, registrations,
quiz attempts, study materials, MCQs, scores, parent links, and admin settings
are saved in the browser's `localStorage` for this origin and browser profile.
Teacher uploads store PDF and Word file bytes with material metadata; MCQ type,
explanations, performance history, and study-plan guidance/resource assignments
are stored in the same repository snapshot. The Teacher Content area has
Books, Quizzes, Past Exams, and Videos sub-tabs, with the five main sections
available from bottom navigation.
Refreshing `http://localhost:8080` preserves those changes. Clearing browser
site data or using a different browser/profile removes or hides this local
demo data. This browser-only store is for local development and is not shared
with other users; configure Firebase and the Admin API for server-backed
persistence.
The demo Student Dashboard presents Mathematics, English, General Science,
Social Studies, Citizenship, and Amharic as subject cards. Selecting a subject
opens its grade-matched materials and timed quiz practice. Grade 8 MAU
Community School Analytics shows recorded assessment metrics, subject and
chapter mastery, Ministry Exam readiness, result review, and remediation-plan
links; teacher-assigned Study Plans remain available from the bottom navigation.
The demo Parent Dashboard shows linked child profiles and provides separate
Children, Progress, Study Plan, and Profile tabs; its progress and plan views
use the same persisted quiz and study-plan records.
The six-section Admin Panel supports account approvals and management, parent
links, score analytics, database actions, and platform settings. Registrations
appear in its approval queue; disabling the approval policy activates new
student and parent accounts and parent links immediately. Student study
resources and timed quizzes, teacher-created materials and MCQs, and parent
progress all use the same session data. Release builds do not enable demo mode.
The app starts in a readable light theme; Teacher dark/high-contrast controls
are scoped to the Teacher Dashboard and do not change other role dashboards.

## Fixed-port web run and verification

From the repository root in PowerShell, run:

```powershell
cd "C:\Users\belay\Desktop\final project"
flutter analyze
flutter run -d chrome --web-port=8080
```

Open `http://localhost:8080` in Chrome and use **Demo as System Admin**
(`admin_mau` / `password123`). Quick persistence check:

1. Visit each Admin tab: **Stats**, **Students**, **Parents**, **Database**,
   **Teachers**, and **Settings**; verify the page content and navigation.
2. Approve or block a test account, update a student's grade/section, link a
   parent and student, reset a test teacher's password, and record or import
   a score. Export the filtered student CSV as a download check.
3. Change the at-risk threshold (for example, to 45%) and save.
4. Refresh the page. Confirm the account, link, grade/section, password reset,
   score, and threshold changes remain visible.

Port 8080 must be free before starting the command. Stop the Flutter run with
Ctrl+C. For server-backed data rather than browser-local demo persistence,
provide the Firebase and `SAAMEP_API_BASE_URL` values described above.

## One-command full-stack development

From the project root, run:

```powershell
.\start_all.bat
```

The launcher starts the backend in its own PowerShell window on port `3000`,
waits for `http://localhost:3000/health`, then starts Flutter Web in Chrome on
port `8080`. It skips `npm install` when `backend/node_modules` is present.
The backend uses Supabase PostgreSQL; set real Supabase values in the ignored
`backend/.env` and apply the database migrations/seed as described in the
backend README before expecting live data. When the backend health check fails,
debug Web runs with `SAAMEP_DEMO_ON_BACKEND_FAILURE=true` start in local Demo
Mode instead of crashing. Configure the `SAAMEP_FIREBASE_*` environment values
to enable live authenticated backend access.

VS Code provides the same setup through **Run SAAMEP Full Stack (Backend +
Chrome)** in the launch dropdown (F5) or as a task from **Terminal: Run Task**.

For persistent administration, configure Firebase and
`SAAMEP_API_BASE_URL`, then apply `../Database/supabase_postgresql/admin_panel_migration.sql`
after the account schema. The backend README documents the authenticated Admin
API and migration setup.

Provide the values at build/run time:

```powershell
flutter run -d chrome `
  --dart-define=SAAMEP_FIREBASE_API_KEY=YOUR_API_KEY `
  --dart-define=SAAMEP_FIREBASE_APP_ID=YOUR_APP_ID `
  --dart-define=SAAMEP_FIREBASE_MESSAGING_SENDER_ID=YOUR_SENDER_ID `
  --dart-define=SAAMEP_FIREBASE_PROJECT_ID=YOUR_PROJECT_ID `
  --dart-define=SAAMEP_FIREBASE_AUTH_DOMAIN=YOUR_PROJECT_ID.firebaseapp.com `
  --dart-define=SAAMEP_FIREBASE_STORAGE_BUCKET=YOUR_PROJECT_ID.firebasestorage.app `
  --dart-define=SAAMEP_API_BASE_URL=https://YOUR_FUNCTIONS_HOST/api
```

Outside local demo mode, on web, cached sessions and the encrypted registration queue use
`flutter_secure_storage`; native targets continue to use SQFlite for session
metadata and secure storage for registration payloads.
