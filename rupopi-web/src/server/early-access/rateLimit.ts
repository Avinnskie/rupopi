import "server-only";

import { Timestamp } from "firebase-admin/firestore";

import { fingerprint } from "./crypto";
import { db } from "./firebase";
import { Problem } from "./problem";

const HOUR = 3_600_000;

// Batas per alamat IP sengaja longgar: satu IP operator seluler di Indonesia
// dipakai bersama banyak orang. Email kembar sudah ditahan di tempat lain.
const LIMITS = {
  register: [
    { per: "ip", max: 20, window: HOUR },
    { per: "ip", max: 60, window: 24 * HOUR },
    { per: "all", max: 400, window: 24 * HOUR },
  ],
  participant: [
    { per: "ip", max: 30, window: HOUR },
    { per: "all", max: 2000, window: 24 * HOUR },
  ],
  signIn: [{ per: "ip", max: 20, window: HOUR }],
  telemetry: [
    { per: "ip", max: 120, window: HOUR },
    { per: "all", max: 10000, window: 24 * HOUR },
  ],
  deleteRequest: [
    { per: "ip", max: 10, window: HOUR },
    { per: "all", max: 200, window: 24 * HOUR },
  ],
} as const;

/**
 * Alamat yang diisi oleh platform hosting, bukan oleh pengunjung. Header yang
 * dikirim sendiri oleh pengunjung ditimpa Vercel sebelum sampai di sini.
 */
export function clientIp(request: Request): string {
  const forwarded =
    request.headers.get("x-vercel-forwarded-for") ?? request.headers.get("x-forwarded-for") ?? "";
  return forwarded.split(",")[0].trim() || "lokal";
}

/** Menghitung percobaan di server. Alamat IP-nya hanya disimpan teracak. */
export async function limit(request: Request, kind: keyof typeof LIMITS): Promise<void> {
  const now = Date.now();
  const ip = clientIp(request);
  const rules = LIMITS[kind].map((rule) => {
    const slot = Math.floor(now / rule.window);
    const who = rule.per === "ip" ? ip : "semua";
    return {
      ...rule,
      ref: db().collection("rateLimits").doc(fingerprint("batas", `${kind}|${who}|${rule.window}|${slot}`)),
      expiresAt: Timestamp.fromMillis((slot + 1) * rule.window),
    };
  });

  const isAllowed = await db().runTransaction(async (tx) => {
    const snaps = await tx.getAll(...rules.map((r) => r.ref));
    const counts = snaps.map((s) => (s.get("count") as number | undefined) ?? 0);
    if (rules.some((r, i) => counts[i] >= r.max)) return false;
    rules.forEach((r, i) => tx.set(r.ref, { count: counts[i] + 1, expiresAt: r.expiresAt }));
    return true;
  });
  if (!isAllowed) {
    throw new Problem(429, "Terlalu banyak percobaan. Coba lagi nanti, ya.");
  }
}
