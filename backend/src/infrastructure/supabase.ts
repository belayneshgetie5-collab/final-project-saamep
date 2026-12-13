import { createClient, SupabaseClient } from "@supabase/supabase-js";
import { HttpError } from "../domain/errors";
import { Language } from "../domain/language";
import {
  AccountStatus,
  RegistrationRecord,
  RegistrationReceipt,
  StudentLinkProfile,
  UserProfile,
} from "../domain/models";
import { AuthRepository, RegistrationCommand } from "../application/ports";
import { AppConfig } from "./config";

let client: SupabaseClient | undefined;
let clientKey: string | undefined;

export function getSupabase(config: AppConfig): SupabaseClient {
  const key = `${config.supabaseUrl}:${config.supabaseServiceRoleKey}`;
  if (!client || clientKey !== key) {
    client = createClient(config.supabaseUrl, config.supabaseServiceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    clientKey = key;
  }
  return client;
}

export class SupabaseAuthRepository implements AuthRepository {
  constructor(private readonly db: SupabaseClient) {}

  async findRegistration(idempotencyKey: string): Promise<RegistrationRecord | null> {
    const { data, error } = await this.db
      .from("registration_idempotency")
      .select("request_fingerprint, firebase_uid, response")
      .eq("idempotency_key", idempotencyKey)
      .maybeSingle();
    if (error) this.fail(error, "find-registration-idempotency");
    return data as RegistrationRecord | null;
  }

  async completeRegistration(command: RegistrationCommand): Promise<RegistrationReceipt> {
    const { data, error } = await this.db.rpc("complete_registration", {
      p_idempotency_key: command.idempotencyKey,
      p_request_fingerprint: command.requestFingerprint,
      p_firebase_uid: command.firebaseUid,
      p_role: command.input.role,
      p_full_name: command.input.fullName,
      p_username: command.input.username,
      p_email: command.input.email,
      p_school: command.input.school,
      p_grade_section: command.input.gradeSection ?? null,
      p_gender: command.input.gender ?? null,
      p_proof_reference: command.input.proofReference ?? null,
      p_parent_id: command.input.parentId ?? null,
      p_security_question: command.input.securityQuestion,
      p_security_answer_hash: command.securityAnswerHash,
      p_linked_student_username: command.input.linkedStudentUsername ?? null,
    });
    if (error) this.fail(error, "complete-registration");
    return data as RegistrationReceipt;
  }

  async findByUsername(username: string): Promise<UserProfile | null> {
    const { data, error } = await this.db.from("users").select("*").eq("username", username).maybeSingle();
    if (error) this.fail(error, "find-user-by-username");
    return data as UserProfile | null;
  }

  async findByEmail(email: string): Promise<UserProfile | null> {
    const { data, error } = await this.db.from("users")
      .select("*").eq("email", email.toLowerCase()).maybeSingle();
    if (error) this.fail(error, "find-user-by-email");
    return data ? this.hydrateRoleProfile(data as UserProfile) : null;
  }

  async findStudentByUsername(username: string): Promise<StudentLinkProfile | null> {
    const { data, error } = await this.db
      .from("users")
      .select("id, username, role, school, status, student_profiles(parent_id)")
      .eq("username", username)
      .eq("role", "Student")
      .maybeSingle();
    if (error) this.fail(error, "find-student-by-username");
    if (!data) return null;
    const row = data as UserProfile & { student_profiles?: Array<{ parent_id: string | null }> };
    return {
      id: row.id,
      username: row.username,
      role: row.role,
      school: row.school,
      status: row.status,
      parent_id: row.student_profiles?.[0]?.parent_id ?? null,
    };
  }

  async findByFirebaseUid(firebaseUid: string): Promise<UserProfile | null> {
    const { data, error } = await this.db
      .from("users")
      .select("*")
      .eq("firebase_uid", firebaseUid)
      .maybeSingle();
    if (error) this.fail(error, "find-user-by-firebase-uid");
    if (!data) return null;
    return this.hydrateRoleProfile(data as UserProfile);
  }

  async findById(userId: string): Promise<UserProfile | null> {
    const { data, error } = await this.db.from("users").select("*").eq("id", userId).maybeSingle();
    if (error) this.fail(error, "find-user-by-id");
    return data ? this.hydrateRoleProfile(data as UserProfile) : null;
  }

  async updatePreferredLanguage(userId: string, language: Language): Promise<UserProfile> {
    const { error } = await this.db.from("users")
      .update({ preferred_language: language, updated_at: new Date().toISOString() })
      .eq("id", userId);
    if (error) this.fail(error, "update-preferred-language");
    const profile = await this.findById(userId);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "No profile is attached to this account.");
    return profile;
  }

  async updateTeacherProfile(
    userId: string,
    fullName: string,
    specialization: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.rpc("update_teacher_profile", {
      p_user_id: userId,
      p_full_name: fullName,
      p_specialization: specialization,
    });
    if (error) this.fail(error, "update-teacher-profile");
    const profile = await this.findById(userId);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "The teacher profile was not found.");
    return profile;
  }

  async updateTeacherSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.rpc("update_teacher_security_question", {
      p_user_id: userId,
      p_security_question: securityQuestion,
      p_security_answer_hash: securityAnswerHash,
    });
    if (error) this.fail(error, "update-teacher-security-question");
    const profile = await this.findById(userId);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "The teacher profile was not found.");
    return profile;
  }

  async updateParentProfile(
    userId: string,
    fullName: string,
    relation: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.rpc("update_parent_profile", {
      p_user_id: userId,
      p_full_name: fullName,
      p_relation: relation,
    });
    if (error) this.fail(error, "update-parent-profile");
    const profile = await this.findById(userId);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "The parent profile was not found.");
    return profile;
  }

  async updateParentSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.rpc("update_parent_security_question", {
      p_user_id: userId,
      p_security_question: securityQuestion,
      p_security_answer_hash: securityAnswerHash,
    });
    if (error) this.fail(error, "update-parent-security-question");
    const profile = await this.findById(userId);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "The parent profile was not found.");
    return profile;
  }

  async updateStudentProfile(
    userId: string,
    fullName: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.from("users")
      .update({ full_name: fullName.trim(), updated_at: new Date().toISOString() })
      .eq("id", userId)
      .eq("role", "Student");
    if (error) this.fail(error, "update-student-profile");
    const profile = await this.findById(userId);
    if (!profile || profile.role !== "Student") {
      throw new HttpError(404, "PROFILE_NOT_FOUND", "The student profile was not found.");
    }
    return profile;
  }

  async updateStudentSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile> {
    const { error } = await this.db.from("users")
      .update({
        security_question: securityQuestion.trim(),
        security_answer_hash: securityAnswerHash,
        updated_at: new Date().toISOString(),
      })
      .eq("id", userId)
      .eq("role", "Student");
    if (error) this.fail(error, "update-student-security-question");
    const profile = await this.findById(userId);
    if (!profile || profile.role !== "Student") {
      throw new HttpError(404, "PROFILE_NOT_FOUND", "The student profile was not found.");
    }
    return profile;
  }

  async updateUserStatus(userId: string, status: AccountStatus): Promise<UserProfile> {
    const { data, error } = await this.db
      .from("users")
      .update({ status, updated_at: new Date().toISOString() })
      .eq("id", userId)
      .select("*")
      .single();
    if (error) this.fail(error, "update-user-status");
    return data as UserProfile;
  }

  async restoreUserStatus(
    userId: string,
    status: AccountStatus,
    updatedAt: string,
    expectedStatus: AccountStatus,
    expectedUpdatedAt: string,
  ): Promise<boolean> {
    const { data, error } = await this.db
      .from("users")
      .update({ status, updated_at: updatedAt })
      .eq("id", userId)
      .eq("status", expectedStatus)
      .eq("updated_at", expectedUpdatedAt)
      .select("id")
      .maybeSingle();
    if (error) this.fail(error, "restore-user-status");
    return Boolean(data);
  }

  async updateLinkStatus(linkId: string, status: AccountStatus): Promise<{ id: string; status: AccountStatus }> {
    const { data, error } = await this.db
      .from("parent_student_links")
      .update({ status, updated_at: new Date().toISOString() })
      .eq("id", linkId)
      .select("id, status")
      .maybeSingle();
    if (error) this.fail(error, "update-parent-student-link");
    if (!data) throw new HttpError(404, "LINK_NOT_FOUND", "The parent-student link was not found.");
    return data as { id: string; status: AccountStatus };
  }

  private async hydrateRoleProfile(profile: UserProfile): Promise<UserProfile> {
    if (profile.role === "Student") {
      const { data, error } = await this.db
        .from("student_profiles")
        .select("grade_section,gender,proof_reference,parent_id")
        .eq("user_id", profile.id)
        .maybeSingle();
      if (error) this.fail(error, "find-student-profile");
      if (!data) throw new HttpError(503, "ROLE_PROFILE_MISSING", "The role profile is temporarily unavailable.");
      return {
        ...profile,
        grade_section: data.grade_section,
        gender: data.gender as string | null,
        proof_reference: data.proof_reference as string | null,
        parent_id: data.parent_id as string | null,
      };
    }
    if (profile.role === "Teacher") {
      const { data, error } = await this.db
        .from("teacher_profiles")
        .select("specialization")
        .eq("user_id", profile.id)
        .maybeSingle();
      if (error) this.fail(error, "find-teacher-profile");
      if (!data) throw new HttpError(503, "ROLE_PROFILE_MISSING", "The teacher profile is temporarily unavailable.");
      return {
        ...profile,
        specialization: data.specialization as string | null,
      };
    }
    if (profile.role === "Parent") {
      const { data, error } = await this.db
        .from("parent_profiles")
        .select("relation,parent_id")
        .eq("user_id", profile.id)
        .maybeSingle();
      if (error) this.fail(error, "find-parent-profile");
      if (!data) throw new HttpError(503, "ROLE_PROFILE_MISSING", "The parent profile is temporarily unavailable.");
      return {
        ...profile,
        relation: data.relation as string | null,
        parent_id_code: data.parent_id as string | null,
      };
    }
    return profile;
  }

  private fail(error: { code?: string; message?: string }, operation: string): never {
    console.error("Supabase repository operation failed", { operation, code: error.code });
    if (error.code === "23505") throw new HttpError(409, "USERNAME_TAKEN", "That username is already in use.");
    if (error.code === "P0001" && error.message === "IDEMPOTENCY_KEY_REUSED") {
      throw new HttpError(409, "IDEMPOTENCY_KEY_REUSED", "This Idempotency-Key was already used for different data.");
    }
    if (error.code === "PGRST116") throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    throw new HttpError(503, "DATABASE_UNAVAILABLE", "The account service is temporarily unavailable.");
  }
}
