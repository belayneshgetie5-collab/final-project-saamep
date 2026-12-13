import { HttpError } from "../domain/errors";
import { randomBytes } from "node:crypto";
import {
  AdminStudentFilter,
  AdminStudentReportRow,
  AdminUserFilter,
  AdminUserUpdate,
  ManagedTeacherInput,
  PlatformSettings,
  StudentScoreInput,
} from "../domain/admin-models";
import { AccountStatus, UserProfile } from "../domain/models";
import { assertActiveAdmin } from "../domain/policies";
import { Language, localizedCsvHeaders } from "../domain/language";
import {
  AdminProfileMirror,
  AdminRepository,
  AuthRepository,
  IdentityProvider,
  PasswordHasher,
} from "./ports";

const providerCode = (error: unknown) =>
  (error as { code?: string } | null)?.code;
const csvCell = (value: string) => {
  const safeValue = /^[=+\-@\t\r]/.test(value) ? `'${value}` : value;
  return `"${safeValue.replace(/"/g, '""')}"`;
};

export class AdminService {
  constructor(
    private readonly repository: AuthRepository,
    private readonly adminRepository: AdminRepository,
    private readonly identity: IdentityProvider,
    private readonly mirror: AdminProfileMirror,
    private readonly passwords: PasswordHasher,
    private readonly schoolName: string,
  ) {}

  async listUsers(adminUid: string, filter: AdminUserFilter) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.listUsers(filter);
  }

  async listStudents(
    adminUid: string,
    filter: AdminStudentFilter,
  ): Promise<AdminStudentReportRow[]> {
    await this.requireAdmin(adminUid);
    const [users, scores] = await Promise.all([
      this.adminRepository.listUsers({ role: "Student" }),
      this.adminRepository.getScores(),
    ]);
    const attemptsByStudent = new Map<string, number[]>();
    for (const score of scores) {
      if (score.source !== "quiz") continue;
      const attempts = attemptsByStudent.get(score.student_user_id) ?? [];
      attempts.push(score.percentage);
      attemptsByStudent.set(score.student_user_id, attempts);
    }

    return users
      .map((user) => {
        const attempts = attemptsByStudent.get(user.id) ?? [];
        return {
          ...user,
          average_score: attempts.length === 0
            ? 0
            : Math.round(attempts.reduce((sum, score) => sum + score, 0) / attempts.length),
          quiz_attempts: attempts.length,
        };
      })
      .filter((user) =>
        (!filter.section ||
          (user.grade_section ?? "")
            .toLowerCase()
            .includes(filter.section.toLowerCase())) &&
        (!filter.gender || user.gender === filter.gender) &&
        (filter.minScore === undefined || user.average_score >= filter.minScore) &&
        (filter.maxScore === undefined || user.average_score <= filter.maxScore),
      );
  }

  async exportStudentsCsv(
    adminUid: string,
    filter: AdminStudentFilter,
    language: Language = "en",
  ): Promise<string> {
    const students = await this.listStudents(adminUid, filter);
    const rows = [
      [
        ...localizedCsvHeaders(language),
      ],
      ...students.map((student) => [
        student.username,
        student.full_name,
        student.email,
        student.grade_section ?? "",
        student.gender ?? "",
        student.status,
        String(student.average_score),
        String(student.quiz_attempts),
      ] as string[]),
    ];
    return `\uFEFF${rows
      .map((row) => row.map(csvCell).join(","))
      .join("\r\n")}`;
  }

  async setUserStatus(
    adminUid: string,
    userId: string,
    status: AccountStatus,
    gradeSection?: string,
  ): Promise<void> {
    const admin = await this.requireAdmin(adminUid);
    const target = await this.repository.findById(userId);
    if (!target) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    if (gradeSection !== undefined) {
      if (target.role !== "Student") {
        throw new HttpError(400, "STUDENT_GRADE_ONLY", "Grade assignments are only valid for student accounts.");
      }
      if (!/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(gradeSection)) {
        throw new HttpError(400, "INVALID_STUDENT_GRADE", "Student grade must be Grade 8.");
      }
    }
    if (
      status === "Active" &&
      target.status === "Pending" &&
      target.role === "Student"
    ) {
      const validGradeSection =
        gradeSection !== undefined &&
        /^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(gradeSection);
      if (!validGradeSection) {
        throw new HttpError(
          400,
          "STUDENT_GRADE_VERIFICATION_REQUIRED",
          "A System Admin must confirm the student's official grade and section before approval.",
        );
      }
      await this.adminRepository.updateUserProfile(userId, {
        fullName: target.full_name,
        gradeSection,
      });
    }
    let updatedRecord: UserProfile;
    try {
      updatedRecord = await this.repository.updateUserStatus(target.id, status);
    } catch (updateError) {
      console.error("Approval update outcome could not be confirmed", {
        updateCode: providerCode(updateError),
        userId: target.id,
      });
      throw new HttpError(503, "APPROVAL_OUTCOME_UNKNOWN", "Approval outcome is uncertain; retry the same update.");
    }
    const updated = {
      ...updatedRecord,
      grade_section: gradeSection ?? target.grade_section,
    };
    try {
      await this.identity.setClaims(target.firebase_uid, { role: target.role, status });
      if (status !== "Active") {
        await this.identity.revokeRefreshTokens(target.firebase_uid);
      }
      await this.mirror.put(updated);
    } catch (syncError) {
      await this.compensateUserStatus(target, updated, syncError);
      throw new HttpError(503, "APPROVAL_SYNC_FAILED", "Approval status could not be synchronized.");
    }
    if (status === "Active") {
      await this.adminRepository.recordVerificationEvent({
        adminUserId: admin.id,
        targetUserId: target.id,
        action: "approved",
        details: {
          username: target.username,
          role: target.role,
          ...(gradeSection == null ? {} : { gradeSection }),
        },
      });
    }
  }

  async rejectPendingUser(adminUid: string, userId: string): Promise<void> {
    const admin = await this.requireAdmin(adminUid);
    const target = await this.repository.findById(userId);
    if (!target) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    if (target.status !== "Pending") {
      throw new HttpError(409, "ACCOUNT_NOT_PENDING", "Only pending registrations can be rejected.");
    }
    await this.adminRepository.recordVerificationEvent({
      adminUserId: admin.id,
      targetUserId: target.id,
      action: "rejected",
      details: { username: target.username, role: target.role },
    });
    await this.deleteUser(adminUid, userId);
  }

  async setLinkStatus(
    adminUid: string,
    linkId: string,
    status: AccountStatus,
  ): Promise<AccountStatus> {
    await this.requireAdmin(adminUid);
    const links = await this.adminRepository.listParentStudentLinks();
    const link = links.find((item) => item.id === linkId);
    if (!link) {
      throw new HttpError(404, "LINK_NOT_FOUND", "The parent-student link was not found.");
    }
    if (status === "Active" && !link.student_user_id) {
      throw new HttpError(
        409,
        "LINK_STUDENT_UNRESOLVED",
        "The student username must resolve to an active Grade 8 student before approval.",
      );
    }
    const updated = await this.repository.updateLinkStatus(linkId, status);
    return updated.status;
  }

  async createTeacher(
    adminUid: string,
    input: Omit<ManagedTeacherInput, "firebaseUid" | "securityAnswerHash" | "securityQuestion">,
  ) {
    await this.requireAdmin(adminUid);
    let identity: { uid: string };
    try {
      identity = await this.identity.createUser({
        email: `${input.username.trim().toLowerCase()}@auth.saamep.invalid`,
        password: input.password,
        displayName: input.fullName,
      });
    } catch (error) {
      console.error("Managed teacher identity creation failed", {
        code: providerCode(error),
      });
      if (providerCode(error) === "auth/email-already-exists") {
        throw new HttpError(409, "USERNAME_TAKEN", "That username is already in use.");
      }
      throw new HttpError(503, "IDENTITY_UNAVAILABLE", "The teacher identity could not be created.");
    }

    let profile: UserProfile;
    try {
      profile = await this.adminRepository.createManagedTeacher({
        firebaseUid: identity.uid,
        fullName: input.fullName,
        username: input.username.trim().toLowerCase(),
        email: input.email.trim().toLowerCase(),
        password: input.password,
        securityQuestion: "Set during first login",
        securityAnswerHash: await this.passwords.hash(randomBytes(32).toString("hex")),
        department: input.department,
      });
    } catch (error) {
      await this.removeIdentity(identity.uid);
      throw error;
    }

    try {
      await this.identity.setClaims(identity.uid, {
        role: "Teacher",
        status: profile.status,
      });
      await this.mirror.put(profile);
    } catch (error) {
      console.error("Managed teacher profile synchronization failed", {
        code: providerCode(error),
        userId: profile.id,
      });
      await this.compensateCreatedTeacher(identity.uid, profile.id);
      throw new HttpError(503, "TEACHER_SYNC_FAILED", "Teacher account synchronization failed; cleanup was attempted.");
    }

    const teacher = (await this.adminRepository.listUsers({
      role: "Teacher",
      search: profile.username,
    })).find((user) => user.id === profile.id);
    if (!teacher) {
      throw new HttpError(503, "TEACHER_CREATE_UNCONFIRMED", "The teacher account was created but could not be reloaded.");
    }
    return teacher;
  }

  async updateUser(
    adminUid: string,
    userId: string,
    changes: AdminUserUpdate,
  ) {
    await this.requireAdmin(adminUid);
    const target = await this.repository.findById(userId);
    if (!target) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    if (typeof changes.gradeSection === "string") {
      if (target.role !== "Student") {
        throw new HttpError(400, "STUDENT_GRADE_ONLY", "Grade assignments are only valid for student accounts.");
      }
      if (!/^(?:grade|year)\s*8(?:\s*(?:(?:\/|,|-)\s*)?(?:section\s*)?[a-z0-9]+)?$/i.test(changes.gradeSection)) {
        throw new HttpError(400, "INVALID_STUDENT_GRADE", "Enter a valid Admin-assigned grade and section.");
      }
    }
    await this.adminRepository.updateUserProfile(userId, changes);
    const updated = await this.repository.findById(userId);
    if (!updated) {
      throw new HttpError(503, "USER_UPDATE_UNCONFIRMED", "The updated profile could not be reloaded.");
    }
    try {
      await this.mirror.put(updated);
    } catch (error) {
      console.error("Admin profile mirror update failed", {
        code: providerCode(error),
        userId,
      });
      throw new HttpError(503, "PROFILE_SYNC_FAILED", "The profile was saved, but its mirror could not be synchronized.");
    }
    const result = (await this.adminRepository.listUsers({
      role: target.role,
      search: target.username,
    })).find((user) => user.id === userId);
    if (!result) {
      throw new HttpError(503, "USER_UPDATE_UNCONFIRMED", "The updated account could not be reloaded.");
    }
    return result;
  }

  async resetUserPassword(
    adminUid: string,
    userId: string,
    newPassword: string,
  ): Promise<void> {
    await this.requireAdmin(adminUid);
    const target = await this.repository.findById(userId);
    if (!target) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    if (target.role !== "Teacher") {
      throw new HttpError(400, "TEACHER_ACCOUNT_REQUIRED", "Password reset is available for Teacher accounts.");
    }
    await this.adminRepository.setMustChangePassword(userId, true);
    try {
      await this.identity.updatePassword(target.firebase_uid, newPassword);
    } catch (error) {
      await this.adminRepository.setMustChangePassword(userId, false);
      console.error("Admin password reset failed", {
        code: providerCode(error),
        userId,
      });
      throw new HttpError(503, "PASSWORD_RESET_FAILED", "The password could not be updated.");
    }
    try {
      await this.identity.revokeRefreshTokens(target.firebase_uid);
    } catch (error) {
      console.error("Admin password reset session revocation failed", {
        code: providerCode(error),
        userId,
      });
      throw new HttpError(
        503,
        "PASSWORD_RESET_PARTIAL",
        "The password changed, but active sessions could not be revoked.",
      );
    }
  }

  async completeCredentialSetup(
    firebaseUid: string,
    input: {
      newPassword: string;
      securityQuestion: string;
      securityAnswer: string;
    },
  ): Promise<void> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    if (!profile || profile.status !== "Active") {
      throw new HttpError(
        403,
        profile?.status === "Pending" ? "pending_approval" : "account_suspended",
        profile?.status === "Pending"
          ? "Your account is pending Admin approval."
          : "An active account is required.",
      );
    }
    if (!profile.must_change_password) {
      throw new HttpError(409, "CREDENTIAL_SETUP_NOT_REQUIRED", "No credential setup is required.");
    }
    try {
      await this.identity.updatePassword(profile.firebase_uid, input.newPassword);
    } catch (error) {
      console.error("Required credential setup password update failed", {
        code: providerCode(error),
        userId: profile.id,
      });
      throw new HttpError(503, "PASSWORD_UPDATE_FAILED", "The new password could not be saved.");
    }
    const answerHash = await this.passwords.hash(input.securityAnswer.toLowerCase());
    await this.adminRepository.completeCredentialSetup(
      profile.id,
      input.securityQuestion,
      answerHash,
    );
    const updated = await this.repository.findById(profile.id);
    if (!updated) {
      throw new HttpError(503, "CREDENTIAL_SETUP_UNCONFIRMED", "Credential setup was saved but the profile could not be reloaded.");
    }
    try {
      await this.mirror.put(updated);
    } catch (error) {
      console.error("Credential setup profile mirror update failed", {
        code: providerCode(error),
        userId: updated.id,
      });
      throw new HttpError(503, "PROFILE_SYNC_FAILED", "Credentials were saved, but the profile mirror could not be synchronized.");
    }
  }

  async deleteUser(adminUid: string, userId: string): Promise<void> {
    const admin = await this.requireAdmin(adminUid);
    const target = await this.repository.findById(userId);
    if (!target) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    if (target.id === admin.id) {
      throw new HttpError(400, "CANNOT_DELETE_SELF", "An administrator cannot delete the active account.");
    }
    const deleted = await this.adminRepository.deleteUser(userId);
    if (!deleted) {
      throw new HttpError(404, "USER_NOT_FOUND", "The requested account was not found.");
    }
    const failures: string[] = [];
    try {
      await this.identity.deleteUser(target.firebase_uid);
    } catch (error) {
      failures.push("identity");
      console.error("Deleted profile has a stale Firebase identity", {
        code: providerCode(error),
        userId,
      });
    }
    try {
      await this.mirror.delete(target.firebase_uid);
    } catch (error) {
      failures.push("mirror");
      console.error("Deleted profile mirror cleanup failed", {
        code: providerCode(error),
        userId,
      });
    }
    if (failures.length > 0) {
      throw new HttpError(
        503,
        "USER_DELETE_PARTIAL",
        `Database account deleted; ${failures.join(" and ")} cleanup needs retry by an administrator.`,
      );
    }
  }

  async listParentStudentLinks(adminUid: string) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.listParentStudentLinks();
  }

  async createParentStudentLink(
    adminUid: string,
    parentUserId: string,
    studentUserId: string,
  ) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.createParentStudentLink(parentUserId, studentUserId);
  }

  async listScores(adminUid: string, studentUserId?: string) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.getScores(studentUserId);
  }

  async recordScore(adminUid: string, input: StudentScoreInput) {
    await this.requireAdmin(adminUid);
    const student = await this.repository.findById(input.studentUserId);
    if (!student || student.role !== "Student") {
      throw new HttpError(400, "STUDENT_NOT_FOUND", "Choose an existing student account.");
    }
    if (student.school !== this.schoolName) {
      throw new HttpError(400, "SCHOOL_NOT_ALLOWED", "Scores can only be recorded for this school.");
    }
    if (input.score > input.maximumScore) {
      throw new HttpError(400, "INVALID_SCORE", "Score cannot exceed the maximum score.");
    }
    return this.adminRepository.recordScore(input);
  }

  async recordScores(adminUid: string, inputs: StudentScoreInput[]) {
    await this.requireAdmin(adminUid);
    const ids = [...new Set(inputs.map((input) => input.studentUserId))];
    const records = await Promise.all(ids.map((id) => this.repository.findById(id)));
    const studentsById = new Map(
      records
        .filter((record): record is UserProfile => record !== null)
        .map((record) => [record.id, record]),
    );
    for (const input of inputs) {
      const student = studentsById.get(input.studentUserId);
      if (!student || student.role !== "Student" || student.status !== "Active") {
        throw new HttpError(400, "STUDENT_NOT_FOUND", "Scores can only be imported for active student accounts.");
      }
      if (student.school !== this.schoolName) {
        throw new HttpError(400, "SCHOOL_NOT_ALLOWED", "Scores can only be recorded for this school.");
      }
      if (
        !Number.isFinite(input.score) ||
        !Number.isFinite(input.maximumScore) ||
        input.maximumScore <= 0 ||
        input.score < 0 ||
        input.score > input.maximumScore
      ) {
        throw new HttpError(400, "INVALID_SCORE", "Each score must be between zero and its positive maximum.");
      }
    }
    return this.adminRepository.recordScores(inputs);
  }

  async getAnalytics(adminUid: string) {
    await this.requireAdmin(adminUid);
    const settings = await this.adminRepository.getSettings();
    return this.adminRepository.getAnalytics(settings.atRiskThreshold);
  }

  async getSettings(adminUid: string) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.getSettings();
  }

  async updateSettings(
    adminUid: string,
    settings: PlatformSettings,
  ): Promise<PlatformSettings> {
    const admin = await this.requireAdmin(adminUid);
    return this.adminRepository.updateSettings(settings, admin.id);
  }

  async getDatabaseStatus(adminUid: string) {
    await this.requireAdmin(adminUid);
    return this.adminRepository.getDatabaseStatus();
  }

  async createBackup(adminUid: string) {
    const admin = await this.requireAdmin(adminUid);
    return this.adminRepository.createBackup(admin.id);
  }

  async seedScores(adminUid: string): Promise<number> {
    await this.requireAdmin(adminUid);
    return this.adminRepository.seedScores();
  }

  async resetDemoData(adminUid: string, confirmation: string): Promise<number> {
    await this.requireAdmin(adminUid);
    if (confirmation !== "RESET DEMO SCORES") {
      throw new HttpError(400, "RESET_CONFIRMATION_REQUIRED", "Type RESET DEMO SCORES to confirm.");
    }
    return this.adminRepository.resetDemoData();
  }

  private async requireAdmin(firebaseUid: string): Promise<UserProfile> {
    const profile = await this.repository.findByFirebaseUid(firebaseUid);
    assertActiveAdmin(profile);
    return profile;
  }

  private async compensateCreatedTeacher(firebaseUid: string, userId: string): Promise<void> {
    try {
      await this.adminRepository.deleteUser(userId);
    } catch (error) {
      console.error("Teacher database compensation failed", {
        code: providerCode(error),
        userId,
      });
    }
    try {
      await this.mirror.delete(firebaseUid);
    } catch (error) {
      console.error("Teacher mirror compensation failed", {
        code: providerCode(error),
      });
    }
    await this.removeIdentity(firebaseUid);
  }

  private async removeIdentity(firebaseUid: string): Promise<void> {
    try {
      await this.identity.deleteUser(firebaseUid);
    } catch (error) {
      console.error("Teacher identity compensation failed", {
        code: providerCode(error),
      });
    }
  }

  private async compensateUserStatus(
    target: UserProfile,
    updated: UserProfile,
    originalError: unknown,
  ): Promise<void> {
    let restored: boolean;
    try {
      restored = await this.repository.restoreUserStatus(
        target.id,
        target.status,
        target.updated_at,
        updated.status,
        updated.updated_at,
      );
    } catch (error) {
      console.error("Approval database compensation failed", { code: providerCode(error) });
      return;
    }
    if (!restored) {
      console.error("Approval database compensation skipped after concurrent status change", {
        userId: target.id,
      });
      return;
    }
    try {
      await this.identity.setClaims(target.firebase_uid, { role: target.role, status: target.status });
    } catch (error) {
      console.error("Approval identity compensation failed", { code: providerCode(error) });
    }
    try {
      await this.mirror.restoreStatus(target.firebase_uid, target.status, target.updated_at);
    } catch (error) {
      console.error("Approval mirror compensation failed", { code: providerCode(error) });
    }
    console.error("Approval sync failed; compensation attempted", {
      operationCode: providerCode(originalError),
      userId: target.id,
    });
  }
}
