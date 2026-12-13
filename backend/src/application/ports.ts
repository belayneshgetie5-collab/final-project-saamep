import {
  AccountStatus,
  RegistrationInput,
  RegistrationRecord,
  RegistrationReceipt,
  Role,
  StudentLinkProfile,
  UserProfile,
} from "../domain/models";
import {
  AdminStudentFilter,
  AdminStudentReportRow,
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
import {
  LearningFilter,
  LearningVideo,
  LearningVideoFilter,
  LearningVideoInput,
  LearningQuiz,
  LearningQuizFilter,
  LearningQuizInput,
  LearningQuizResult,
  LearningMaterial,
  LearningMaterialInput,
  StudentMaterialProgress,
  StudentMaterialProgressInput,
  LearningQuestion,
  LearningQuestionInput,
  QuizQuestion,
  QuizQuestionInput,
  QuizResultAnswer,
  ParentLearningDashboard,
  QuizAttempt,
  QuizAttemptInput,
  RegionalAttemptRecord,
  OfficialRegionalResult,
  RegionalResultFilter,
  RegionalResultUploadInput,
  TeacherStudentChapterPerformance,
  SignedUpload,
  StoredMaterialFile,
  StudyPlan,
  StudyPlanInput,
  StudyPlanProgressInput,
  TeacherContributionSummary,
} from "../domain/learning-models";
import { Language } from "../domain/language";

export interface RegistrationCommand {
  idempotencyKey: string;
  requestFingerprint: string;
  firebaseUid: string;
  input: RegistrationInput;
  securityAnswerHash: string;
}

export interface AuthRepository {
  findRegistration(idempotencyKey: string): Promise<RegistrationRecord | null>;
  completeRegistration(command: RegistrationCommand): Promise<RegistrationReceipt>;
  findByUsername(username: string): Promise<UserProfile | null>;
  findByEmail(email: string): Promise<UserProfile | null>;
  findStudentByUsername(username: string): Promise<StudentLinkProfile | null>;
  findByFirebaseUid(firebaseUid: string): Promise<UserProfile | null>;
  findById(userId: string): Promise<UserProfile | null>;
  updatePreferredLanguage(userId: string, language: Language): Promise<UserProfile>;
  updateTeacherProfile(
    userId: string,
    fullName: string,
    specialization: string,
  ): Promise<UserProfile>;
  updateTeacherSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile>;
  updateParentProfile(
    userId: string,
    fullName: string,
    relation: string,
  ): Promise<UserProfile>;
  updateParentSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile>;
  updateStudentProfile(userId: string, fullName: string): Promise<UserProfile>;
  updateStudentSecurityQuestion(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<UserProfile>;
  updateUserStatus(userId: string, status: AccountStatus): Promise<UserProfile>;
  restoreUserStatus(
    userId: string,
    status: AccountStatus,
    updatedAt: string,
    expectedStatus: AccountStatus,
    expectedUpdatedAt: string,
  ): Promise<boolean>;
  updateLinkStatus(linkId: string, status: AccountStatus): Promise<{ id: string; status: AccountStatus }>;
}

export interface IdentityProvider {
  createUser(input: { email: string; password: string; displayName: string }): Promise<{ uid: string }>;
  deleteUser(uid: string): Promise<void>;
  setClaims(uid: string, claims: { role: Role; status: AccountStatus }): Promise<void>;
  updatePassword(uid: string, password: string): Promise<void>;
  revokeRefreshTokens(uid: string): Promise<void>;
}

export interface ProfileMirror {
  put(profile: UserProfile): Promise<void>;
}

export interface PasswordHasher {
  hash(value: string): Promise<string>;
  compare(value: string, hash: string): Promise<boolean>;
}

export interface ApprovalMirror {
  put(profile: UserProfile): Promise<void>;
  restoreStatus(firebaseUid: string, status: AccountStatus, updatedAt: string): Promise<void>;
}

export interface AdminRepository {
  listUsers(filter: AdminUserFilter): Promise<AdminUser[]>;
  updateUserProfile(userId: string, changes: AdminUserUpdate): Promise<AdminUser>;
  deleteUser(userId: string): Promise<AdminUser | null>;
  createManagedTeacher(input: ManagedTeacherInput): Promise<UserProfile>;
  setMustChangePassword(userId: string, required: boolean): Promise<void>;
  completeCredentialSetup(
    userId: string,
    securityQuestion: string,
    securityAnswerHash: string,
  ): Promise<void>;
  recordVerificationEvent(event: AccountVerificationEvent): Promise<void>;
  listParentStudentLinks(): Promise<ParentStudentLink[]>;
  createParentStudentLink(parentUserId: string, studentUserId: string): Promise<ParentStudentLink>;
  getScores(studentUserId?: string): Promise<StudentScore[]>;
  recordScore(input: StudentScoreInput): Promise<StudentScore>;
  recordScores(inputs: StudentScoreInput[]): Promise<StudentScore[]>;
  getAnalytics(atRiskThreshold: number): Promise<AnalyticsStats>;
  getSettings(): Promise<PlatformSettings>;
  updateSettings(settings: PlatformSettings, updatedBy: string): Promise<PlatformSettings>;
  getDatabaseStatus(): Promise<DatabaseStatus>;
  createBackup(adminUserId: string): Promise<BackupReceipt>;
  seedScores(): Promise<number>;
  resetDemoData(): Promise<number>;
}

export interface LearningRepository {
  getTeacherContributionSummary(
    teacherId: string,
  ): Promise<TeacherContributionSummary>;
  listVideos(
    filter: LearningVideoFilter,
    teacherId?: string,
  ): Promise<LearningVideo[]>;
  getVideo(id: string): Promise<LearningVideo | null>;
  createVideo(authorId: string, input: LearningVideoInput): Promise<LearningVideo>;
  updateVideo(id: string, input: LearningVideoInput): Promise<LearningVideo>;
  deleteVideo(id: string): Promise<void>;
  listMaterials(filter: LearningFilter): Promise<LearningMaterial[]>;
  getMaterial(id: string): Promise<LearningMaterial | null>;
  createMaterial(authorId: string, input: LearningMaterialInput): Promise<LearningMaterial>;
  storeMaterialFile(
    authorId: string,
    fileName: string,
    mimeType: string,
    temporaryPath: string,
  ): Promise<StoredMaterialFile>;
  deleteMaterialFile(filePath: string): Promise<void>;
  updateMaterial(id: string, input: LearningMaterialInput): Promise<LearningMaterial>;
  deleteMaterial(id: string): Promise<void>;
  createMaterialUpload(authorId: string, fileName: string, contentType: string): Promise<SignedUpload>;
  createMaterialDownload(filePath: string, fileName?: string): Promise<string>;
  listStudentMaterialProgress(
    studentId: string,
    materialIds: string[],
  ): Promise<StudentMaterialProgress[]>;
  upsertStudentMaterialProgress(
    studentId: string,
    input: StudentMaterialProgressInput,
  ): Promise<StudentMaterialProgress>;
  listQuestions(filter: LearningFilter): Promise<LearningQuestion[]>;
  getQuestions(ids: string[]): Promise<LearningQuestion[]>;
  createQuestion(authorId: string, input: LearningQuestionInput): Promise<LearningQuestion>;
  updateQuestion(id: string, input: LearningQuestionInput): Promise<LearningQuestion>;
  deleteQuestion(id: string): Promise<void>;
  listQuizzes(
    filter: LearningQuizFilter,
    teacherId?: string,
    publishedOnly?: boolean,
  ): Promise<LearningQuiz[]>;
  getQuiz(id: string): Promise<LearningQuiz | null>;
  createQuiz(authorId: string, input: LearningQuizInput): Promise<LearningQuiz>;
  updateQuiz(id: string, input: Partial<LearningQuizInput>): Promise<LearningQuiz>;
  deleteQuiz(id: string): Promise<void>;
  listQuizQuestions(quizId: string, includeAnswerKey: boolean): Promise<QuizQuestion[]>;
  getQuizQuestion(id: string): Promise<QuizQuestion | null>;
  createQuizQuestion(quizId: string, input: QuizQuestionInput): Promise<QuizQuestion>;
  updateQuizQuestion(id: string, input: QuizQuestionInput): Promise<QuizQuestion>;
  deleteQuizQuestion(id: string): Promise<void>;
  createLearningQuizResult(
    studentId: string,
    quiz: LearningQuiz,
    answers: QuizResultAnswer[],
    questions: QuizQuestion[],
  ): Promise<LearningQuizResult>;
  getLearningQuizResult(studentId: string, resultId: string): Promise<LearningQuizResult | null>;
  getCachedQuizExplanation(
    questionId: string,
    studentChoice: string,
    language: Language,
  ): Promise<{ explanation: string; modelUsed: string } | null>;
  cacheQuizExplanation(
    questionId: string,
    studentChoice: string,
    explanation: string,
    modelUsed: string,
    language: Language,
  ): Promise<void>;
  createQuizAttempt(
    studentUserId: string,
    input: QuizAttemptInput,
    questions: LearningQuestion[],
  ): Promise<QuizAttempt>;
  createRegionalExamAttempt(
    studentUserId: string,
    input: {
      quizId: string;
      subject: string;
      assessment: string;
      examYear: string;
      score: number;
      total: number;
      answers: QuizAttemptInput["answers"];
      review: QuizAttempt["review"];
    },
  ): Promise<QuizAttempt>;
  listRegionalAttemptRecords(filter: RegionalResultFilter): Promise<RegionalAttemptRecord[]>;
  listPendingRegionalAttempts(studentUserId: string): Promise<Array<{
    id: string;
    subject: string;
    assessment: string;
    examYear: string | null;
    completedAt: string;
  }>>;
  publishRegionalAttemptIds(attemptIds: string[], adminUserId: string): Promise<string[]>;
  upsertOfficialRegionalResults(
    records: Array<RegionalResultUploadInput & {
      studentId: string;
      studentUsername: string;
      rollNo: string | null;
      publishedByAdminId: string;
    }>,
  ): Promise<Array<{ studentId: string; examYear: string; subject: string }>>;
  listOfficialRegionalResults(studentUserId?: string): Promise<OfficialRegionalResult[]>;
  resolveRegionalStudent(identifier: string): Promise<{
    id: string;
    username: string;
    fullName: string;
    school: string;
    gradeSection: string | null;
    rollNo: string | null;
  } | null>;
  getQuizAttempt(studentUserId: string, attemptId: string): Promise<QuizAttempt | null>;
  listQuizAttempts(studentUserId: string): Promise<QuizAttempt[]>;
  listStudentChapterPerformance(
    studentUserId: string,
  ): Promise<TeacherStudentChapterPerformance[]>;
  createStudyPlan(authorId: string, input: StudyPlanInput): Promise<StudyPlan>;
  listStudyPlans(studentUserId: string): Promise<StudyPlan[]>;
  listTeacherStudyPlans(teacherId: string): Promise<StudyPlan[]>;
  getStudyPlan(planId: string): Promise<StudyPlan | null>;
  updateStudyPlan(
    teacherId: string,
    planId: string,
    input: StudyPlanInput,
  ): Promise<StudyPlan>;
  deleteStudyPlan(teacherId: string, planId: string): Promise<void>;
  updateStudyPlanProgress(
    studentId: string,
    planId: string,
    input: StudyPlanProgressInput,
  ): Promise<StudyPlan>;
  getParentDashboard(parentUserId: string): Promise<ParentLearningDashboard>;
  getCachedExplanation(questionId: string, language: Language): Promise<string | null>;
  cacheExplanation(questionId: string, explanation: string, language: Language): Promise<void>;
}

export interface AdminProfileMirror extends ApprovalMirror {
  delete(firebaseUid: string): Promise<void>;
}

export interface RegistrationResult {
  receipt: RegistrationReceipt;
  replayed: boolean;
}
