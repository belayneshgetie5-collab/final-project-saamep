import { SupabaseClient } from "@supabase/supabase-js";
import { HttpError } from "../domain/errors";
import {
  AdminUser,
  AdminUserFilter,
  AdminUserUpdate,
  AccountVerificationEvent,
  AnalyticsStats,
  BackupReceipt,
  DatabaseStatus,
  ManagedTeacherInput,
  ParentStudentLink,
  PlatformSettings,
  StudentScore,
  StudentScoreInput,
} from "../domain/admin-models";
import { Role, UserProfile } from "../domain/models";
import { AdminRepository } from "../application/ports";

type Row = Record<string, unknown>;

const ADMIN_USER_FIELDS =
  "id,username,email,full_name,role,status,school,created_at,updated_at,must_change_password";
const PAGE_SIZE = 500;

export class SupabaseAdminRepository implements AdminRepository {
  constructor(
    private readonly db: SupabaseClient,
    private readonly databaseName: string,
  ) {}

  async listUsers(filter: AdminUserFilter): Promise<AdminUser[]> {
    const userRows: Row[] = [];
    for (let offset = 0; ; offset += PAGE_SIZE) {
      const { data, error } = await this.db
        .from("users")
        .select(ADMIN_USER_FIELDS)
        .order("created_at", { ascending: false })
        .range(offset, offset + PAGE_SIZE - 1);
      if (error) this.fail(error, "admin-list-users");
      const page = (data ?? []) as Row[];
      userRows.push(...page);
      if (page.length < PAGE_SIZE) break;
    }

    const ids = userRows.map((row) => stringValue(row.id));
    const [studentRows, teacherRows, parentRows, linkRows] = await Promise.all([
      this.rowsForIds("student_profiles", "user_id,grade_section,gender,proof_reference,parent_id", ids),
      this.rowsForIds("teacher_profiles", "user_id,department,specialization", ids),
      this.rowsForIds("parent_profiles", "user_id,parent_id", ids),
      this.rowsForIds(
        "parent_student_links",
        "parent_user_id,student_user_id,status",
        ids,
        "parent_user_id",
      ),
    ]);
    const studentsById = new Map(
      studentRows.map((row) => [stringValue(row.user_id), row]),
    );
    const teachersById = new Map(
      teacherRows.map((row) => [stringValue(row.user_id), row]),
    );
    const parentsById = new Map(
      parentRows.map((row) => [stringValue(row.user_id), row]),
    );
    const studentIds = [...new Set(linkRows.flatMap((row) =>
      typeof row.student_user_id === "string" ? [row.student_user_id] : [],
    ))];
    const linkedStudents = await this.rowsForIds("users", "id,username", studentIds, "id");
    const usernamesById = new Map(
      linkedStudents.map((row) => [stringValue(row.id), stringValue(row.username)]),
    );
    const linksByParent = new Map<string, Row>();
    for (const link of linkRows) {
      if (stringValue(link.status) === "Active" && !linksByParent.has(stringValue(link.parent_user_id))) {
        linksByParent.set(stringValue(link.parent_user_id), link);
      }
    }
    const users = userRows.map((row) => {
      const id = stringValue(row.id);
      const link = linksByParent.get(id);
      return {
        id,
        username: stringValue(row.username),
        email: stringValue(row.email),
        full_name: stringValue(row.full_name),
        role: stringValue(row.role) as Role,
        status: stringValue(row.status) as AdminUser["status"],
        school: stringValue(row.school),
        created_at: stringValue(row.created_at),
        updated_at: stringValue(row.updated_at),
        grade_section: nullableString(studentsById.get(id)?.grade_section),
        gender: nullableString(studentsById.get(id)?.gender),
        proof_reference: nullableString(studentsById.get(id)?.proof_reference),
        parent_id: nullableString(
          studentsById.get(id)?.parent_id ?? parentsById.get(id)?.parent_id,
        ),
        department: nullableString(
          teachersById.get(id)?.specialization ?? teachersById.get(id)?.department,
        ),
        linked_student_id: link ? stringValue(link.student_user_id) : null,
        linked_student_username: link
          ? usernamesById.get(stringValue(link.student_user_id)) ?? null
          : null,
        must_change_password: Boolean(row.must_change_password),
      };
    });
    const search = filter.search?.trim().toLowerCase();
    return users.filter((user) =>
      (!filter.role || user.role === filter.role) &&
      (!filter.status || user.status === filter.status) &&
      (!search ||
        user.username.toLowerCase().includes(search) ||
        user.full_name.toLowerCase().includes(search) ||
        user.email.toLowerCase().includes(search)),
    );
  }

  async updateUserProfile(userId: string, changes: AdminUserUpdate): Promise<AdminUser> {
    const { data, error } = await this.db
      .from("users")
      .update({ full_name: changes.fullName.trim(), updated_at: new Date().toISOString() })
      .eq("id", userId)
      .select("id")
      .maybeSingle();
    if (error) this.fail(error, "admin-update-user");
    if (!data) throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");

    const user = await this.getUser(userId);
    if (
      user.role === "Student" &&
      (changes.gradeSection !== undefined || changes.gender !== undefined)
    ) {
      const { error: profileError } = await this.db
        .from("student_profiles")
        .update({
          grade_section: changes.gradeSection,
          ...(changes.gender !== undefined ? { gender: changes.gender } : {}),
          updated_at: new Date().toISOString(),
        })
        .eq("user_id", userId);
      if (profileError) this.fail(profileError, "admin-update-student-profile");
    }
    if (user.role === "Teacher" && changes.department !== undefined) {
      const { error: profileError } = await this.db
        .from("teacher_profiles")
        .update({
          department: changes.department,
          updated_at: new Date().toISOString(),
        })
        .eq("user_id", userId);
      if (profileError) this.fail(profileError, "admin-update-teacher-profile");
    }
    return this.getUser(userId);
  }

  async deleteUser(userId: string): Promise<AdminUser | null> {
    let target: AdminUser;
    try {
      target = await this.getUser(userId);
    } catch (error) {
      if (error instanceof HttpError && error.status === 404) return null;
      throw error;
    }
    const { data, error } = await this.db
      .from("users")
      .delete()
      .eq("id", userId)
      .select("id")
      .maybeSingle();
    if (error) this.fail(error, "admin-delete-user");
    return data ? target : null;
  }

  async createManagedTeacher(input: ManagedTeacherInput): Promise<UserProfile> {
    const { data, error } = await this.db.rpc("admin_create_teacher", {
      p_firebase_uid: input.firebaseUid,
      p_full_name: input.fullName,
      p_username: input.username,
      p_email: input.email,
      p_school: "MAU Community School",
      p_security_question: input.securityQuestion,
      p_security_answer_hash: input.securityAnswerHash,
      p_department: input.department,
    });
    if (error) this.fail(error, "admin-create-teacher");
    const row = Array.isArray(data) ? data[0] : data;
    if (!row || typeof row !== "object") {
      throw new HttpError(503, "TEACHER_CREATE_FAILED", "The teacher account could not be confirmed.");
    }
    return row as UserProfile;
  }

  async setMustChangePassword(userId: string, required: boolean): Promise<void> {
    const { data, error } = await this.db
      .from("users")
      .update({
        must_change_password: required,
        updated_at: new Date().toISOString(),
      })
      .eq("id", userId)
      .select("id")
      .maybeSingle();
    if (error) this.fail(error, "admin-set-password-reset-required");
    if (!data) throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
  }

  async completeCredentialSetup(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<void> {
    const { data, error } = await this.db
      .from("users")
      .update({
        security_question: securityQuestion.trim(),
        security_answer_hash: securityAnswerHash,
        must_change_password: false,
        updated_at: new Date().toISOString(),
      })
      .eq("id", userId)
      .eq("must_change_password", true)
      .select("id")
      .maybeSingle();
    if (error) this.fail(error, "complete-required-credential-setup");
    if (!data) throw new HttpError(409, "CREDENTIAL_SETUP_NOT_REQUIRED", "This account does not require credential setup.");
  }

  async recordVerificationEvent(event: AccountVerificationEvent): Promise<void> {
    const { error } = await this.db
      .from("admin_verification_events")
      .upsert(
        {
          admin_user_id: event.adminUserId,
          target_user_id: event.targetUserId,
          action: event.action,
          details: event.details,
        },
        { onConflict: "target_user_id,action", ignoreDuplicates: true },
      );
    if (error) this.fail(error, "admin-record-verification-event");
  }

  async listParentStudentLinks(): Promise<ParentStudentLink[]> {
    const { data, error } = await this.db
      .from("parent_student_links")
      .select("id,parent_user_id,student_user_id,student_username,parent_id_code,status,created_at,updated_at")
      .order("created_at", { ascending: false });
    if (error) this.fail(error, "admin-list-parent-student-links");
    const links = (data ?? []) as Row[];
    const userIds = [...new Set(links.flatMap((link) => [
      stringValue(link.parent_user_id),
      ...(typeof link.student_user_id === "string" ? [link.student_user_id] : []),
    ]))];
    const users = await this.rowsForIds("users", "id,username,full_name", userIds);
    const byId = new Map(users.map((row) => [stringValue(row.id), row]));
    return links.map((link) => {
      const parentId = stringValue(link.parent_user_id);
      const studentId = nullableString(link.student_user_id);
      const parent = byId.get(parentId);
      const student = studentId ? byId.get(studentId) : undefined;
      const studentUsername = nullableString(link.student_username);
      if (!parent || (studentId && !student)) {
        throw new HttpError(503, "LINK_PROFILE_MISSING", "A linked account profile is unavailable.");
      }
      return {
        id: stringValue(link.id),
        parent_user_id: parentId,
        parent_username: stringValue(parent.username),
        parent_full_name: stringValue(parent.full_name),
        student_user_id: studentId,
        student_username: student
          ? stringValue(student.username)
          : studentUsername ?? "unknown",
        student_full_name: student
          ? stringValue(student.full_name)
          : studentUsername ?? "",
        parent_id_code: nullableString(link.parent_id_code),
        status: stringValue(link.status) as ParentStudentLink["status"],
        created_at: stringValue(link.created_at),
        updated_at: stringValue(link.updated_at),
      };
    });
  }

  async createParentStudentLink(
    parentUserId: string,
    studentUserId: string,
  ): Promise<ParentStudentLink> {
    const { data, error } = await this.db.rpc("admin_create_parent_student_link", {
      p_parent_user_id: parentUserId,
      p_student_user_id: studentUserId,
    });
    if (error) this.fail(error, "admin-create-parent-student-link");
    const row = Array.isArray(data) ? data[0] as Row | undefined : data as Row | null;
    if (!row) throw new HttpError(503, "LINK_CREATE_FAILED", "The parent-student link could not be confirmed.");
    const created = await this.listParentStudentLinks();
    const link = created.find((candidate) => candidate.id === stringValue(row.id));
    if (!link) throw new HttpError(503, "LINK_CREATE_FAILED", "The created link could not be loaded.");
    return link;
  }

  async getScores(studentUserId?: string): Promise<StudentScore[]> {
    let query = this.db
      .from("student_scores")
      .select("id,student_user_id,subject,assessment,score,maximum_score,source,recorded_at")
      .order("recorded_at", { ascending: false });
    if (studentUserId) query = query.eq("student_user_id", studentUserId);
    const { data, error } = await query;
    if (error) this.fail(error, "admin-list-scores");
    const scores = (data ?? []) as Row[];
    const userIds = [...new Set(scores.map((row) => stringValue(row.student_user_id)))];
    const users = await this.rowsForIds("users", "id,username,full_name", userIds);
    const byId = new Map(users.map((row) => [stringValue(row.id), row]));
    return scores.map((row) => {
      const studentId = stringValue(row.student_user_id);
      const user = byId.get(studentId);
      if (!user) throw new HttpError(503, "SCORE_PROFILE_MISSING", "A score's student profile is unavailable.");
      const score = numberValue(row.score);
      const maximumScore = numberValue(row.maximum_score);
      return {
        id: stringValue(row.id),
        student_user_id: studentId,
        student_username: stringValue(user.username),
        student_full_name: stringValue(user.full_name),
        subject: stringValue(row.subject),
        assessment: stringValue(row.assessment),
        score,
        maximum_score: maximumScore,
        percentage: Math.round(score / maximumScore * 100),
        recorded_at: stringValue(row.recorded_at),
        source: stringValue(row.source),
      };
    });
  }

  async recordScore(input: StudentScoreInput): Promise<StudentScore> {
    const { data, error } = await this.db
      .from("student_scores")
      .insert({
        student_user_id: input.studentUserId,
        subject: input.subject.trim(),
        assessment: input.assessment.trim(),
        score: input.score,
        maximum_score: input.maximumScore,
        source: "teacher",
      })
      .select("id")
      .single();
    if (error) this.fail(error, "admin-record-score");
    const score = (await this.getScores(input.studentUserId))
      .find((item) => item.id === stringValue((data as Row).id));
    if (!score) throw new HttpError(503, "SCORE_CREATE_FAILED", "The score was saved but could not be reloaded.");
    return score;
  }

  async recordScores(inputs: StudentScoreInput[]): Promise<StudentScore[]> {
    if (inputs.length === 0) return [];
    const { data, error } = await this.db
      .from("student_scores")
      .insert(
        inputs.map((input) => ({
          student_user_id: input.studentUserId,
          subject: input.subject.trim(),
          assessment: input.assessment.trim(),
          score: input.score,
          maximum_score: input.maximumScore,
          source: "teacher",
        })),
      )
      .select("id");
    if (error) this.fail(error, "admin-import-scores");
    const ids = new Set(((data ?? []) as Row[]).map((row) => stringValue(row.id)));
    const allScores = await this.getScores();
    const saved = allScores.filter((score) => ids.has(score.id));
    if (saved.length !== inputs.length) {
      throw new HttpError(
        503,
        "SCORE_IMPORT_UNCONFIRMED",
        "The score rows were inserted but could not all be reloaded.",
      );
    }
    return saved;
  }

  async getAnalytics(atRiskThreshold: number): Promise<AnalyticsStats> {
    const { data, error } = await this.db.rpc("admin_get_analytics", {
      p_at_risk_threshold: atRiskThreshold,
    });
    if (error) this.fail(error, "admin-analytics");
    if (!data || typeof data !== "object") {
      throw new HttpError(503, "ANALYTICS_UNAVAILABLE", "Platform analytics could not be loaded.");
    }
    return { ...(data as Omit<AnalyticsStats, "platformStatus">), platformStatus: "Online" };
  }

  async getSettings(): Promise<PlatformSettings> {
    const { data, error } = await this.db
      .from("platform_settings")
      .select("at_risk_threshold,approval_required,session_cache_minutes")
      .eq("id", 1)
      .single();
    if (error) this.fail(error, "admin-get-settings");
    const row = data as Row;
    return {
      atRiskThreshold: numberValue(row.at_risk_threshold),
      approvalRequired: booleanValue(row.approval_required),
      sessionCacheMinutes: numberValue(row.session_cache_minutes),
    };
  }

  async updateSettings(
    settings: PlatformSettings,
    updatedBy: string,
  ): Promise<PlatformSettings> {
    const { error } = await this.db
      .from("platform_settings")
      .upsert({
        id: 1,
        at_risk_threshold: settings.atRiskThreshold,
        approval_required: settings.approvalRequired,
        session_cache_minutes: settings.sessionCacheMinutes,
        updated_by: updatedBy,
        updated_at: new Date().toISOString(),
      });
    if (error) this.fail(error, "admin-update-settings");
    return this.getSettings();
  }

  async getDatabaseStatus(): Promise<DatabaseStatus> {
    const tableNames = [
      "users",
      "student_profiles",
      "teacher_profiles",
      "parent_profiles",
      "admin_profiles",
      "parent_student_links",
      "registration_idempotency",
      "auth_rate_limits",
      "student_scores",
      "platform_settings",
      "admin_backups",
      "admin_verification_events",
      "learning_materials",
      "learning_questions",
      "quiz_attempts",
      "official_regional_results",
      "study_plans",
      "question_explanations",
    ];
    const tables = await Promise.all(tableNames.map(async (name) => {
      const { count, error } = await this.db
        .from(name)
        .select("*", { count: "exact", head: true });
      if (error) this.fail(error, `admin-count-${name}`);
      return { name, recordCount: count ?? 0 };
    }));
    const { data: backup, error: backupError } = await this.db
      .from("admin_backups")
      .select("created_at")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (backupError) this.fail(backupError, "admin-last-backup");
    return {
      status: "Online",
      databaseName: this.databaseName,
      serverTime: new Date().toISOString(),
      tables,
      lastBackupAt: backup ? stringValue((backup as Row).created_at) : null,
    };
  }

  async createBackup(adminUserId: string): Promise<BackupReceipt> {
    const { data, error } = await this.db.rpc("admin_create_backup", {
      p_admin_user_id: adminUserId,
    });
    if (error) this.fail(error, "admin-create-backup");
    if (!data || typeof data !== "object") {
      throw new HttpError(503, "BACKUP_FAILED", "The database backup could not be confirmed.");
    }
    const result = data as Row;
    return {
      id: stringValue(result.id),
      createdAt: stringValue(result.createdAt),
      recordCounts: (result.recordCounts ?? {}) as Record<string, number>,
    };
  }

  async seedScores(): Promise<number> {
    const { data, error } = await this.db.rpc("admin_seed_demo_scores");
    if (error) this.fail(error, "admin-seed-scores");
    return numberValue(data);
  }

  async resetDemoData(): Promise<number> {
    const { data, error } = await this.db.rpc("admin_reset_demo_scores");
    if (error) this.fail(error, "admin-reset-demo-data");
    return numberValue(data);
  }

  private async getUser(userId: string): Promise<AdminUser> {
    const users = await this.listUsers({});
    const user = users.find((item) => item.id === userId);
    if (!user) throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    return user;
  }

  private async rowsForIds(
    table: string,
    fields: string,
    ids: string[],
    key = "user_id",
  ): Promise<Row[]> {
    if (ids.length === 0) return [];
    const results: Row[] = [];
    for (let offset = 0; offset < ids.length; offset += PAGE_SIZE) {
      const page = ids.slice(offset, offset + PAGE_SIZE);
      const { data, error } = await this.db
        .from(table)
        .select(fields)
        .in(key, page);
      if (error) this.fail(error, `admin-read-${table}`);
      results.push(...(data ?? []).map(asRow));
    }
    return results;
  }

  private fail(error: { code?: string; message?: string }, operation: string): never {
    console.error("Supabase admin repository operation failed", {
      operation,
      code: error.code,
    });
    if (error.code === "23505") {
      throw new HttpError(409, "USERNAME_TAKEN", "That username is already in use.");
    }
    if (error.code === "PGRST116") {
      throw new HttpError(404, "RECORD_NOT_FOUND", "The requested record was not found.");
    }
    if (error.code === "P0001" && error.message?.includes("Invalid parent-student pair")) {
      throw new HttpError(400, "INVALID_PARENT_STUDENT_LINK", "Select an existing Parent and Student from the same school.");
    }
    throw new HttpError(503, "DATABASE_UNAVAILABLE", "The admin data service is temporarily unavailable.");
  }
}

function stringValue(value: unknown): string {
  if (typeof value !== "string" || value.length === 0) {
    throw new HttpError(503, "DATABASE_RESPONSE_INVALID", "The database returned incomplete admin data.");
  }
  return value;
}

function asRow(value: unknown): Row {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    throw new HttpError(503, "DATABASE_RESPONSE_INVALID", "The database returned an invalid admin record.");
  }
  return Object.fromEntries(Object.entries(value));
}

function nullableString(value: unknown): string | null {
  return typeof value === "string" ? value : null;
}

function numberValue(value: unknown): number {
  const parsed = typeof value === "number" ? value : Number(value);
  if (!Number.isFinite(parsed)) {
    throw new HttpError(503, "DATABASE_RESPONSE_INVALID", "The database returned invalid numeric data.");
  }
  return parsed;
}

function booleanValue(value: unknown): boolean {
  if (typeof value !== "boolean") {
    throw new HttpError(503, "DATABASE_RESPONSE_INVALID", "The database returned invalid settings.");
  }
  return value;
}
