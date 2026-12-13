import { HttpError } from "./errors";
import { AccountStatus, PublicRole, Role, StudentLinkProfile, UserProfile } from "./models";

export function requireActive(status: AccountStatus): void {
  if (status === "Pending") {
    throw new HttpError(403, "pending_approval", "Your account is pending Admin approval.");
  }
  if (status !== "Active") {
    throw new HttpError(
      403,
      "account_suspended",
      "Your account has been suspended. Contact the school administrator.",
    );
  }
}

export function assertPublicRole(role: Role): asserts role is PublicRole {
  if (role !== "Student" && role !== "Parent") {
    throw new HttpError(400, "INVALID_ROLE", "Only Student and Parent accounts can register.");
  }
}

export function assertConfiguredSchool(school: string, configuredSchool: string): void {
  if (school.trim() !== configuredSchool) {
    throw new HttpError(400, "SCHOOL_NOT_ALLOWED", `Registration is limited to ${configuredSchool}.`);
  }
}

export function assertValidStudentLink(
  candidate: StudentLinkProfile | null,
  expectedUsername: string,
  parentSchool: string,
): asserts candidate is StudentLinkProfile {
  if (!candidate || candidate.username !== expectedUsername || candidate.role !== "Student") {
    throw new HttpError(400, "INVALID_STUDENT_LINK", "No student account matches that exact username.");
  }
  if (candidate.school !== parentSchool) {
    throw new HttpError(400, "INVALID_STUDENT_LINK", "The student must belong to the same school.");
  }
}

export function assertActiveAdmin(profile: UserProfile | null): asserts profile is UserProfile {
  if (!profile || profile.role !== "Admin" || profile.status !== "Active") {
    throw new HttpError(403, "ADMIN_REQUIRED", "An active administrator account is required.");
  }
}
