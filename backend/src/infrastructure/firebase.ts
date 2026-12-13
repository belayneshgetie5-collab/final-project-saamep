import { Auth, getAuth } from "firebase-admin/auth";
import { App, getApps, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";
import { AccountStatus, Role, UserProfile } from "../domain/models";
import { ApprovalMirror, IdentityProvider, ProfileMirror } from "../application/ports";

const app: App = getApps()[0] ?? initializeApp();
export const firebaseAuth = getAuth(app);
export const firestore = getFirestore(app);

export class FirebaseIdentityProvider implements IdentityProvider {
  constructor(private readonly auth: Auth) {}

  async createUser(input: { email: string; password: string; displayName: string }) {
    const user = await this.auth.createUser(input);
    return { uid: user.uid };
  }

  async deleteUser(uid: string): Promise<void> {
    await this.auth.deleteUser(uid);
  }

  async setClaims(uid: string, claims: { role: Role; status: AccountStatus }): Promise<void> {
    await this.auth.setCustomUserClaims(uid, {
      role: claims.role.toLowerCase(),
      status: claims.status.toLowerCase(),
    });
  }

  async updatePassword(uid: string, password: string): Promise<void> {
    await this.auth.updateUser(uid, { password });
  }

  async revokeRefreshTokens(uid: string): Promise<void> {
    await this.auth.revokeRefreshTokens(uid);
  }
}

export class FirestoreProfileMirror implements ProfileMirror, ApprovalMirror {
  constructor(private readonly store: Firestore) {}

  async put(profile: UserProfile): Promise<void> {
    await this.store.collection("users").doc(profile.firebase_uid).set({
      id: profile.id,
      firebaseUid: profile.firebase_uid,
      role: profile.role.toLowerCase(),
      fullName: profile.full_name,
      username: profile.username,
      school: profile.school,
      gradeSection: profile.grade_section ?? null,
      status: profile.status.toLowerCase(),
      mustChangePassword: profile.must_change_password ?? false,
      createdAt: profile.created_at,
      updatedAt: profile.updated_at,
    });
  }

  async restoreStatus(firebaseUid: string, status: AccountStatus, updatedAt: string): Promise<void> {
    await this.store.collection("users").doc(firebaseUid).set(
      { status: status.toLowerCase(), updatedAt },
      { merge: true },
    );
  }

  async delete(firebaseUid: string): Promise<void> {
    await this.store.collection("users").doc(firebaseUid).delete();
  }
}
