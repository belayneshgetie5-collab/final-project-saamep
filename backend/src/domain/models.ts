import { Language } from "./language";

export const ROLES = ["Student", "Teacher", "Parent", "Admin"] as const;
export type Role = (typeof ROLES)[number];
export type PublicRole = Extract<Role, "Student" | "Parent">;

export const ACCOUNT_STATUSES = ["Pending", "Active", "Suspended", "Blocked", "Rejected"] as const;
export type AccountStatus = (typeof ACCOUNT_STATUSES)[number];
export type LinkStatus = AccountStatus;

export interface UserProfile {
  id: string;
  firebase_uid: string;
  role: Role;
  full_name: string;
  username: string;
  email: string;
  school: string;
  status: AccountStatus;
  security_question: string;
  security_answer_hash: string;
  created_at: string;
  updated_at: string;
  grade_section?: string | null;
  gender?: string | null;
  proof_reference?: string | null;
  parent_id?: string | null;
  must_change_password?: boolean;
  specialization?: string | null;
  relation?: string | null;
  parent_id_code?: string | null;
  preferred_language?: Language;
}

export interface StudentLinkProfile {
  id: string;
  username: string;
  role: Role;
  school: string;
  status?: AccountStatus;
  parent_id?: string | null;
}

export interface RegistrationInput {
  role: PublicRole;
  fullName: string;
  username: string;
  email: string;
  password: string;
  school: string;
  gradeSection?: string;
  securityQuestion: string;
  securityAnswer: string;
  gender?: string;
  proofReference?: string;
  parentId?: string;
  linkedStudentUsername?: string;
}

export interface RegistrationReceipt {
  registrationId: string;
  username: string;
  role: PublicRole;
  status: "Pending" | "Active";
  school: string;
}

export interface RegistrationRecord {
  request_fingerprint: string;
  firebase_uid: string;
  response: RegistrationReceipt;
}

export type SafeProfileResponse = {
  id: string;
  username: string;
  fullName: string;
  role: Role;
  status: "Active";
  school: string;
  mustChangePassword: boolean;
  sessionCacheMinutes: number;
  preferredLanguage: Language;
  securityQuestion?: string;
  gradeSection?: string | null;
  gender?: string | null;
  specialization?: string | null;
  relation?: string | null;
  parentIdCode?: string | null;
};
