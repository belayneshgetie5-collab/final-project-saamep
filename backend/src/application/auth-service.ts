import { createHmac } from "node:crypto";
import { setTimeout as delay } from "node:timers/promises";
import { HttpError } from "../domain/errors";
import {
  RegistrationInput,
  RegistrationRecord,
  RegistrationReceipt,
  SafeProfileResponse,
  UserProfile,
} from "../domain/models";
import { Language } from "../domain/language";
import {
  assertConfiguredSchool,
  requireActive,
} from "../domain/policies";
import {
  AuthRepository,
  IdentityProvider,
  PasswordHasher,
  ProfileMirror,
  AdminRepository,
  RegistrationResult,
} from "./ports";

const syntheticEmail = (username: string) => `${username.trim().toLowerCase()}@auth.saamep.invalid`;
const providerCode = (error: unknown) => (error as { code?: string } | null)?.code;

export class AuthService {
  constructor(
    private readonly repository: AuthRepository,
    private readonly identity: IdentityProvider,
    private readonly mirror: ProfileMirror,
    private readonly passwords: PasswordHasher,
    private readonly fingerprintKey: string,
    private readonly schoolName: string,
    private readonly adminRepository?: AdminRepository,
  ) {}

  async register(input: RegistrationInput, idempotencyKey: string): Promise<RegistrationResult> {
    assertConfiguredSchool(input.school, this.schoolName);
    const fingerprint = this.fingerprint(input);
    const stored = await this.repository.findRegistration(idempotencyKey);
    if (stored) return this.replay(stored, fingerprint);

    const securityAnswerHash = await this.passwords.hash(input.securityAnswer.toLowerCase());
    let identity: { uid: string };
    try {
      identity = await this.identity.createUser({
        email: syntheticEmail(input.username),
        password: input.password,
        displayName: input.fullName,
      });
    } catch (error) {
      console.error("Firebase identity creation failed", { code: providerCode(error) });
      if (providerCode(error) === "auth/email-already-exists") {
        const completed = await this.findCompletedAfterCollision(idempotencyKey, fingerprint);
        if (completed) return this.replay(completed, fingerprint);
        throw new HttpError(409, "USERNAME_TAKEN", "That username is already in use.");
      }
      throw new HttpError(503, "IDENTITY_UNAVAILABLE", "The identity service is temporarily unavailable.");
    }

    let receipt: RegistrationReceipt;
    try {
      receipt = await this.repository.completeRegistration({
        idempotencyKey,
        requestFingerprint: fingerprint,
        firebaseUid: identity.uid,
        input,
        securityAnswerHash,
      });
    } catch (registrationError) {
      const completed = await this.readRegistrationAfterFailure(idempotencyKey);
      if (completed) {
        if (completed.request_fingerprint !== fingerprint) {
          await this.removeCreatedIdentity(identity.uid);
          throw new HttpError(409, "IDEMPOTENCY_KEY_REUSED", "This Idempotency-Key was already used for different data.");
        }
        return this.replay(completed, fingerprint);
      }

      await this.removeCreatedIdentity(identity.uid);
      throw registrationError;
    }

    let profile = await this.repository.findByFirebaseUid(identity.uid);
    if (!profile) {
      throw new HttpError(503, "REGISTRATION_PROFILE_UNAVAILABLE", "Registration completed but profile sync is pending.");
    }
    receipt = { ...receipt, status: this.registrationStatus(profile) };
    await this.synchronizeProfile(profile);
    return { receipt, replayed: false };
  }

  async getActiveProfile(firebaseUid: string): Promise<SafeProfileResponse> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) throw new HttpError(403, "ACCESS_DENIED", "An active account is required.");
    requireActive(profile.status);
    return {
      id: profile.id,
      username: profile.username,
      fullName: profile.full_name,
      role: profile.role,
      status: "Active",
      school: profile.school,
      mustChangePassword: profile.must_change_password ?? false,
      securityQuestion: profile.security_question,
      gradeSection: profile.grade_section ?? null,
      gender: profile.gender ?? null,
      specialization: profile.specialization ?? null,
      relation: profile.relation ?? null,
      parentIdCode: profile.parent_id_code ?? profile.parent_id ?? null,
      sessionCacheMinutes: (await this.adminRepository?.getSettings())?.sessionCacheMinutes ?? 1440,
      preferredLanguage: profile.preferred_language ?? "en",
    };
  }

  async updatePreferredLanguage(
    firebaseUid: string,
    language: Language,
  ): Promise<SafeProfileResponse> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) throw new HttpError(403, "ACCESS_DENIED", "An active account is required.");
    requireActive(profile.status);
    await this.repository.updatePreferredLanguage(profile.id, language);
    return this.getActiveProfile(firebaseUid);
  }

  async resolveLoginIdentity(identifier: string): Promise<{ firebaseEmail: string }> {
    const normalized = identifier.trim().toLowerCase();
    const profile = normalized.includes("@")
      ? await this.repository.findByEmail(normalized)
      : await this.repository.findByUsername(normalized.replace(/^@/, ""));
    const username = profile?.username ??
      `lookup-${createHmac("sha256", this.fingerprintKey).update(normalized).digest("hex").slice(0, 24)}`;
    return { firebaseEmail: syntheticEmail(username) };
  }

  async assertActiveAccount(firebaseUid: string): Promise<Language> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) {
      throw new HttpError(403, "ACCESS_DENIED", "An active account is required.");
    }
    requireActive(profile.status);
    return profile.preferred_language ?? "en";
  }

  async updateTeacherProfile(
    firebaseUid: string,
    input: { fullName: string; specialization: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveTeacher(firebaseUid);
    const updated = await this.repository.updateTeacherProfile(
      profile.id,
      input.fullName,
      input.specialization,
    );
    await this.synchronizeProfile(updated);
    return this.getActiveProfile(firebaseUid);
  }

  async updateTeacherSecurityQuestion(
    firebaseUid: string,
    input: { securityQuestion: string; securityAnswer: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveTeacher(firebaseUid);
    const securityAnswerHash = await this.passwords.hash(
      input.securityAnswer.trim().toLowerCase(),
    );
    const updated = await this.repository.updateTeacherSecurityQuestion(
      profile.id,
      input.securityQuestion,
      securityAnswerHash,
    );
    await this.synchronizeProfile(updated);
    return this.getActiveProfile(firebaseUid);
  }

  async updateParentProfile(
    firebaseUid: string,
    input: { fullName: string; relation: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveParent(firebaseUid);
    const updated = await this.repository.updateParentProfile(
      profile.id,
      input.fullName,
      input.relation,
    );
    await this.synchronizeProfile(updated);
    return this.getActiveProfile(firebaseUid);
  }

  async getParentProfile(firebaseUid: string): Promise<SafeProfileResponse> {
    await this.requireActiveParent(firebaseUid);
    return this.getActiveProfile(firebaseUid);
  }

  async updateParentSecurityQuestion(
    firebaseUid: string,
    input: { securityQuestion: string; securityAnswer: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveParent(firebaseUid);
    const securityAnswerHash = await this.passwords.hash(
      input.securityAnswer.trim().toLowerCase(),
    );
    const updated = await this.repository.updateParentSecurityQuestion(
      profile.id,
      input.securityQuestion,
      securityAnswerHash,
    );
    await this.synchronizeProfile(updated);
    return this.getActiveProfile(firebaseUid);
  }

  async getStudentProfile(firebaseUid: string): Promise<SafeProfileResponse> {
    await this.requireActiveStudent(firebaseUid);
    return this.getActiveProfile(firebaseUid);
  }

  async updateStudentProfile(
    firebaseUid: string,
    input: { fullName: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveStudent(firebaseUid);
    const updated = await this.repository.updateStudentProfile(
      profile.id,
      input.fullName,
    );
    await this.synchronizeProfile(updated);
    return this.getStudentProfile(firebaseUid);
  }

  async updateStudentSecurityQuestion(
    firebaseUid: string,
    input: { securityQuestion: string; securityAnswer: string },
  ): Promise<SafeProfileResponse> {
    const profile = await this.requireActiveStudent(firebaseUid);
    const securityAnswerHash = await this.passwords.hash(
      input.securityAnswer.trim().toLowerCase(),
    );
    const updated = await this.repository.updateStudentSecurityQuestion(
      profile.id,
      input.securityQuestion,
      securityAnswerHash,
    );
    await this.synchronizeProfile(updated);
    return this.getStudentProfile(firebaseUid);
  }

  private async requireActiveTeacher(firebaseUid: string): Promise<UserProfile> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "No profile is attached to this account.");
    requireActive(profile.status);
    if (profile.role !== "Teacher") {
      throw new HttpError(403, "FORBIDDEN", "Only active teachers can update their profile.");
    }
    return profile;
  }

  private async requireActiveParent(firebaseUid: string): Promise<UserProfile> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) throw new HttpError(404, "PROFILE_NOT_FOUND", "No profile is attached to this account.");
    requireActive(profile.status);
    if (profile.role !== "Parent") {
      throw new HttpError(403, "FORBIDDEN", "Only active parents can update their profile.");
    }
    return profile;
  }

  private async requireActiveStudent(firebaseUid: string): Promise<UserProfile> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile) {
      throw new HttpError(403, "ACCESS_DENIED", "An active Grade 8 student account is required.");
    }
    requireActive(profile.status);
    if (profile.role !== "Student") {
      throw new HttpError(403, "FORBIDDEN", "Only active students can update their profile.");
    }
    if (!/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(profile.grade_section ?? "")) {
      throw new HttpError(403, "STUDENT_GRADE_UNSUPPORTED", "Student access is limited to Grade 8.");
    }
    return profile;
  }

  async getRecoveryQuestion(username: string): Promise<string> {
    const profile = await this.repository.findByUsername(username);
    if (!profile) throw new HttpError(404, "ACCOUNT_NOT_FOUND", "No account matches that username.");
    return profile.security_question;
  }

  async recover(username: string, answer: string, newPassword: string): Promise<void> {
    const profile = await this.repository.findByUsername(username);
    if (!profile || !(await this.passwords.compare(answer, profile.security_answer_hash))) {
      throw new HttpError(401, "RECOVERY_FAILED", "The username or security answer is incorrect.");
    }
    if (
      profile.status === "Blocked" ||
      profile.status === "Suspended" ||
      profile.status === "Rejected"
    ) {
      throw new HttpError(
        403,
        "account_suspended",
        "Your account has been suspended. Contact the school administrator.",
      );
    }
    try {
      await this.identity.updatePassword(profile.firebase_uid, newPassword);
    } catch (error) {
      console.error("Password update failed", { code: providerCode(error) });
      throw new HttpError(503, "PASSWORD_RESET_FAILED", "The password could not be updated.");
    }
    try {
      await this.identity.revokeRefreshTokens(profile.firebase_uid);
    } catch (error) {
      console.error("Password reset token revocation failed", { code: providerCode(error) });
      throw new HttpError(503, "TOKEN_REVOCATION_FAILED", "Password changed, but sessions could not be revoked.");
    }
  }

  private fingerprint(input: RegistrationInput): string {
    return createHmac("sha256", this.fingerprintKey)
      .update(JSON.stringify(input))
      .digest("hex");
  }

  private async replay(record: RegistrationRecord, fingerprint: string): Promise<RegistrationResult> {
    if (record.request_fingerprint !== fingerprint) {
      throw new HttpError(409, "IDEMPOTENCY_KEY_REUSED", "This Idempotency-Key was already used for different data.");
    }
    let profile = await this.repository.findByFirebaseUid(record.firebase_uid);
    if (!profile) {
      throw new HttpError(503, "REGISTRATION_PROFILE_UNAVAILABLE", "The registration profile is temporarily unavailable.");
    }
    const status = this.registrationStatus(profile);
    await this.synchronizeProfile(profile);
    return {
      receipt: { ...record.response, status },
      replayed: true,
    };
  }

  private registrationStatus(
    profile: UserProfile,
  ): "Pending" | "Active" {
    if (
      profile.status === "Blocked" ||
      profile.status === "Suspended" ||
      profile.status === "Rejected"
    ) {
      throw new HttpError(
        403,
        "account_suspended",
        "Your account has been suspended. Contact the school administrator.",
      );
    }
    return profile.status;
  }

  private async findCompletedAfterCollision(
    idempotencyKey: string,
    fingerprint: string,
  ): Promise<RegistrationRecord | null> {
    for (let attempt = 0; attempt < 5; attempt += 1) {
      const record = await this.repository.findRegistration(idempotencyKey);
      if (record) {
        if (record.request_fingerprint !== fingerprint) {
          throw new HttpError(409, "IDEMPOTENCY_KEY_REUSED", "This Idempotency-Key was already used for different data.");
        }
        return record;
      }
      await delay(100 * (attempt + 1));
    }
    return null;
  }

  private async readRegistrationAfterFailure(idempotencyKey: string): Promise<RegistrationRecord | null> {
    try {
      return await this.repository.findRegistration(idempotencyKey);
    } catch (error) {
      console.error("Registration outcome could not be confirmed", { code: providerCode(error) });
      throw new HttpError(
        503,
        "REGISTRATION_OUTCOME_UNKNOWN",
        "Registration outcome is uncertain; retry with the same Idempotency-Key.",
      );
    }
  }

  private async removeCreatedIdentity(uid: string): Promise<void> {
    try {
      await this.identity.deleteUser(uid);
    } catch (cleanupError) {
      console.error("Registration identity compensation failed", {
        operation: "delete-auth-identity",
        code: providerCode(cleanupError),
      });
      throw new HttpError(
        503,
        "REGISTRATION_CLEANUP_FAILED",
        "Registration failed and identity cleanup needs operator attention.",
      );
    }
  }

  private async synchronizeProfile(profile: UserProfile): Promise<void> {
    try {
      await this.identity.setClaims(profile.firebase_uid, { role: profile.role, status: profile.status });
    } catch (error) {
      console.error("Registration identity claims sync failed", { code: providerCode(error) });
      throw new HttpError(503, "PROFILE_SYNC_FAILED", "Registration completed; profile synchronization will retry.");
    }
    try {
      await this.mirror.put(profile);
    } catch (error) {
      console.error("Registration Firestore mirror sync failed", { code: providerCode(error) });
      throw new HttpError(503, "PROFILE_SYNC_FAILED", "Registration completed; profile synchronization will retry.");
    }
  }
}
