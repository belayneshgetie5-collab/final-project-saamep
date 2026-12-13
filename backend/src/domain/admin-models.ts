import { AccountStatus, Role } from "./models";

export interface AdminUser {
  id: string;
  username: string;
  email: string;
  full_name: string;
  role: Role;
  status: AccountStatus;
  school: string;
  created_at: string;
  updated_at: string;
  grade_section: string | null;
  gender: string | null;
  proof_reference: string | null;
  parent_id: string | null;
  must_change_password: boolean;
  department: string | null;
  linked_student_id: string | null;
  linked_student_username: string | null;
}

export interface AdminUserFilter {
  role?: Role;
  status?: AccountStatus;
  search?: string;
}

export interface AdminStudentFilter {
  section?: string;
  gender?: "Female" | "Male" | "Other" | "Prefer not to say";
  minScore?: number;
  maxScore?: number;
}

export interface AdminStudentReportRow extends AdminUser {
  average_score: number;
  quiz_attempts: number;
}

export interface AdminUserUpdate {
  fullName: string;
  gradeSection?: string | null;
  gender?: string | null;
  department?: string | null;
}

export interface ManagedTeacherInput {
  firebaseUid: string;
  fullName: string;
  username: string;
  email: string;
  password: string;
  securityQuestion: string;
  securityAnswerHash: string;
  department: string;
}

export interface ParentStudentLink {
  id: string;
  parent_user_id: string;
  parent_username: string;
  parent_full_name: string;
  student_user_id: string | null;
  student_username: string;
  student_full_name: string;
  parent_id_code?: string | null;
  status: AccountStatus;
  created_at: string;
  updated_at: string;
}

export interface StudentScore {
  id: string;
  student_user_id: string;
  student_username: string;
  student_full_name: string;
  subject: string;
  assessment: string;
  score: number;
  maximum_score: number;
  percentage: number;
  recorded_at: string;
  source: string;
}

export interface StudentScoreInput {
  studentUserId: string;
  subject: string;
  assessment: string;
  score: number;
  maximumScore: number;
}

export interface PlatformSettings {
  atRiskThreshold: number;
  approvalRequired: boolean;
  sessionCacheMinutes: number;
}

export interface AnalyticsStats {
  totalStudents: number;
  activeStudents: number;
  pendingStudents: number;
  totalTeachers: number;
  totalParents: number;
  totalAdmins: number;
  platformStatus: "Online" | "Offline";
  averageScore: number;
  excellentPercent: number;
  goodPercent: number;
  atRiskPercent: number;
  scoredStudents: number;
  totalScores: number;
  genderPerformance: Record<string, number>;
}

export interface DatabaseTableStatus {
  name: string;
  recordCount: number;
}

export interface DatabaseStatus {
  status: "Online" | "Offline";
  databaseName: string;
  serverTime: string;
  tables: DatabaseTableStatus[];
  lastBackupAt: string | null;
}

export interface BackupReceipt {
  id: string;
  createdAt: string;
  recordCounts: Record<string, number>;
}

export interface AccountVerificationEvent {
  adminUserId: string;
  targetUserId: string;
  action: "approved" | "rejected";
  details: Record<string, string>;
}
