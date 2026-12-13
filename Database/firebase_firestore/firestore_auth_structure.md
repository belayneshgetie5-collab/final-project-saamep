# Firestore authentication profile mirror

Firestore is a read/write-denied backend mirror. Supabase PostgreSQL remains
authoritative for username uniqueness, roles, statuses, role profiles,
recovery-question data, and parent-student links. Firebase Authentication owns
password credentials. The Functions Admin SDK is the only supported writer or
reader of the mirror. Flutter must remove direct Firestore reads and obtain
authorization/profile data from `GET /auth/profile`.

## Document shape

Collection: `users/{firebaseUid}` (document ID is the Firebase Auth UID).

```json
{
  "id": "supabase-user-uuid",
  "firebaseUid": "firebase-auth-uid",
  "role": "student",
  "fullName": "Example Learner",
  "username": "example.learner",
  "school": "MAU Community School",
  "gradeSection": "Year 1 / Section A",
  "status": "pending",
  "mustChangePassword": false,
  "createdAt": "server-generated ISO timestamp",
  "updatedAt": "server-generated ISO timestamp"
}
```

`gradeSection` may be `null`. The mirror must never contain a password,
Firebase ID/refresh token, synthetic login email, security answer, answer hash,
or security question. The security question and bcrypt answer hash stay in the
Supabase `users` table. Parent/student associations stay in the
`parent_student_links` table; newly requested links have `Pending` status.

## Constraints and indexes

* One profile per Firebase UID; Supabase enforces `firebase_uid` uniqueness and
  a case-normalized unique username. Firestore document IDs mirror the UID.
* `role` is normalized lowercase (`student`, `teacher`, `parent`, `admin`);
  public registration accepts only `Student` and `Parent`.
* `status` is normalized lowercase (`pending`, `active`, `blocked`). Pending and
  Blocked profiles are denied by the profile gate.
* Profile reads are by exact document ID only. No Firestore client query/index
  is required; API reads are served from PostgreSQL.
* Firestore Rules below deny client reads, writes, queries, and list operations.
  Admin SDK calls from Cloud Functions bypass these rules.

## Firestore Security Rules

Use the accompanying `firestore.rules` file when configuring the project.
Do not grant client reads based only on Firebase sign-in: the client must call
the REST profile gate, and sensitive authorization must always use the backend.
