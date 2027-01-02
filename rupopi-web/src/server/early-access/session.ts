import "server-only";

import { cookies } from "next/headers";

import { admins, isEmulator, isStorageReady } from "./config";
import { auth } from "./firebase";
import { Problem } from "./problem";

const HOURS = 8;
const COOKIE = isEmulator ? "rupopi-admin" : "__Host-rupopi-admin";
const options = {
  httpOnly: true,
  secure: !isEmulator,
  sameSite: "strict",
  path: "/",
} as const;

export interface Admin {
  uid: string;
  email: string;
}

interface Claims {
  uid: string;
  email?: string;
  email_verified?: boolean;
  firebase: { sign_in_provider: string };
}

/** Hanya akun Google yang emailnya ada di daftar server. */
function toAdmin(claims: Claims): Admin | null {
  const email = claims.email?.toLowerCase();
  if (!email || !claims.email_verified || claims.firebase.sign_in_provider !== "google.com") return null;
  return admins.includes(email) ? { uid: claims.uid, email } : null;
}

export async function startSession(idToken: string): Promise<Admin> {
  let adminAuth;
  try {
    adminAuth = auth();
  } catch (error) {
    if (error instanceof Problem) throw error;
    throw new Problem(503, "Konfigurasi kredensial server Early Access belum valid.");
  }
  const claims = await adminAuth
    .verifyIdToken(idToken, true)
    .catch(() => null);
  if (!claims) throw new Problem(401, "Sesi masuknya tidak dikenali. Coba masuk lagi.");
  const admin = toAdmin(claims);
  if (!admin) throw new Problem(403, "Akun ini tidak punya akses ke Control Center.");
  if (Date.now() / 1000 - claims.auth_time > 5 * 60) {
    throw new Problem(401, "Sesi masuknya sudah lama. Coba masuk lagi.");
  }
  const maxAge = HOURS * 3600;
  const cookie = await adminAuth.createSessionCookie(idToken, { expiresIn: maxAge * 1000 });
  (await cookies()).set(COOKIE, cookie, { ...options, maxAge });
  return admin;
}

export async function endSession(): Promise<void> {
  const admin = await currentAdmin();
  if (admin) {
    await auth()
      .revokeRefreshTokens(admin.uid)
      .catch(() => null);
  }
  (await cookies()).set(COOKIE, "", { ...options, maxAge: 0 });
}

/** Diperiksa ulang di setiap permintaan, termasuk apakah sesinya dicabut. */
export async function currentAdmin(): Promise<Admin | null> {
  const cookie = (await cookies()).get(COOKIE)?.value;
  if (!cookie || !isStorageReady) return null;
  try {
    const claims = await auth().verifySessionCookie(cookie, true);
    return toAdmin(claims);
  } catch {
    return null;
  }
}

export async function requireAdmin(): Promise<Admin> {
  const admin = await currentAdmin();
  if (!admin) throw new Problem(401, "Sesi admin sudah berakhir. Masuk lagi, ya.");
  return admin;
}
